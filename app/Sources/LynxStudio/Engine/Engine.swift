import Foundation

/// What the models need from Lynx. Tests replace it with a fake.
protocol Engine: Sendable {
    func preview(_ request: PreviewRequest, in folder: URL) async throws -> PreviewReply
    func run(script: String, in folder: URL) async throws -> RunResult
}

struct RunResult: Equatable, Sendable {
    let output: String
    /// Lynx's error message, empty when the script finished.
    let error: String
}

enum EngineFailure: LocalizedError, Equatable {
    case notInstalled
    case tooSlow
    case crashed(String)

    var errorDescription: String? {
        switch self {
        case .notInstalled: "The Lynx engine is not installed. Run “make setup” in the lynx-studio folder."
        case .tooSlow: "The script took too long and was stopped."
        case .crashed(let details): "The engine stopped unexpectedly. \(details)"
        }
    }
}

struct PythonEngine: Engine {
    static let previewTimeout: Duration = .seconds(10)

    let python: URL
    var timeout = previewTimeout

    func preview(_ request: PreviewRequest, in folder: URL) async throws -> PreviewReply {
        let input = try JSONEncoder().encode(request)
        let result = try await withTimeout { try await start(["-m", "lynx_studio"], in: folder, input: input) }
        guard result.status == 0 else { throw crash(result) }
        return try JSONDecoder().decode(PreviewReply.self, from: result.output)
    }

    /// Runs the file like a terminal would, with no time limit: the user has a Stop button.
    func run(script: String, in folder: URL) async throws -> RunResult {
        let result = try await start(["-m", "lynx.main", script], in: folder)
        return RunResult(
            output: String(decoding: result.output, as: UTF8.self),
            error: String(decoding: result.errors, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private func start(_ arguments: [String], in folder: URL, input: Data = Data()) async throws -> ProcessRunner.Result {
        guard FileManager.default.isExecutableFile(atPath: python.path) else { throw EngineFailure.notInstalled }
        return try await ProcessRunner(python: python).run(arguments, in: folder, input: input)
    }

    private func crash(_ result: ProcessRunner.Result) -> EngineFailure {
        let lastLine = String(decoding: result.errors, as: UTF8.self).split(separator: "\n").last
        return .crashed(lastLine.map(String.init) ?? "Status \(result.status).")
    }

    private func withTimeout<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await work() }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw EngineFailure.tooSlow
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }
}

extension PythonEngine {
    /// The build writes the engine's location into the app; see `scripts/build-app.sh`.
    static let locationKey = "LynxEngineDirectory"

    static func installed() -> PythonEngine {
        let folder = Bundle.main.object(forInfoDictionaryKey: locationKey) as? String ?? ""
        return PythonEngine(python: URL(filePath: folder).appending(path: ".venv/bin/python"))
    }
}
