import Foundation

/// Runs one Python process to its end. Cancelling the task kills the process.
struct ProcessRunner: Sendable {
    struct Result: Sendable {
        let output: Data
        let errors: Data
        let status: Int32
    }

    let python: URL

    func run(_ arguments: [String], in folder: URL, input: Data = Data()) async throws -> Result {
        let process = Process()
        process.executableURL = python
        process.arguments = arguments
        process.currentDirectoryURL = folder
        // Apps start without a terminal's locale; Lynx files are always UTF-8.
        process.environment = ProcessInfo.processInfo.environment.merging(["PYTHONUTF8": "1"]) { $1 }

        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        let running = RunningProcess(process)

        return try await withTaskCancellationHandler {
            try running.start()
            // Both pipes are read while the process runs: a full pipe would block it forever.
            async let output = Self.readAll(stdout)
            async let errors = Self.readAll(stderr)
            Self.write(input, to: stdin)
            let result = await Result(output: output, errors: errors, status: running.waitForExit())
            try Task.checkCancellation()
            return result
        } onCancel: {
            running.kill()
        }
    }

    private static func readAll(_ pipe: Pipe) async -> Data {
        let handle = pipe.fileHandleForReading
        return await offCooperativePool { handle.readDataToEndOfFile() }
    }

    private static func write(_ data: Data, to pipe: Pipe) {
        let handle = pipe.fileHandleForWriting
        DispatchQueue.global().async {
            // A process that exits early closes its end; its exit status already tells that story.
            try? handle.write(contentsOf: data)
            try? handle.close()
        }
    }
}

/// `Process` is not thread-safe, and cancelling can come from any thread, even before the start.
private final class RunningProcess: @unchecked Sendable {
    private let process: Process
    private let lock = NSLock()
    private var cancelled = false
    private let exited = DispatchSemaphore(value: 0)

    init(_ process: Process) {
        self.process = process
        // Not `waitUntilExit()`: called from another thread it can miss the exit and wait forever.
        process.terminationHandler = { [exited] _ in exited.signal() }
    }

    func start() throws {
        try lock.withLock {
            if cancelled { throw CancellationError() }
            try process.run()
        }
    }

    func kill() {
        lock.withLock {
            cancelled = true
            // SIGKILL: a script stuck in a loop may not get to handle anything gentler.
            if process.isRunning { Darwin.kill(process.processIdentifier, SIGKILL) }
        }
    }

    func waitForExit() async -> Int32 {
        await offCooperativePool { [process, exited] in
            exited.wait()
            return process.terminationStatus
        }
    }
}

/// Runs blocking work on a thread of its own, so it cannot starve Swift's shared ones.
private func offCooperativePool<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
    await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: work()) }
    }
}
