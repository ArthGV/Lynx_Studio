import Foundation

@testable import LynxStudio

let repository = URL(filePath: #filePath).appending(path: "../../../..").standardizedFileURL
let samples = repository.appending(path: "contract/samples")
let realEngine = PythonEngine(python: repository.appending(path: "engine/.venv/bin/python"))

/// A fresh copy of the sample files, so tests can write.
func makeProject() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "lynx-studio-\(UUID().uuidString)")
    try FileManager.default.copyItem(at: samples, to: folder)
    return folder.resolvingSymlinksInPath()
}

func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

func contractReply(_ name: String) throws -> PreviewReply {
    let url = repository.appending(path: "contract/cases/\(name).json")
    return try JSONDecoder().decode(PreviewReply.self, from: Data(contentsOf: url))
}

/// Answers from a closure, so tests control timing and results.
struct FakeEngine: Engine {
    var answer: @Sendable (PreviewRequest) async throws -> PreviewReply
    func preview(_ request: PreviewRequest, in folder: URL) async throws -> PreviewReply { try await answer(request) }
    func run(script: String, in folder: URL) async throws -> RunResult { RunResult(output: "", error: "") }
}
