import Foundation
import Observation

/// An open `.lx` file. It saves itself: shortly after typing stops, and before it runs or closes.
@MainActor @Observable
final class ScriptDocument {
    static let saveDelay: Duration = .seconds(1)
    static let outputLimit = 100_000  // characters shown; a loop that prints can produce far more

    let url: URL
    private(set) var text = ""
    private(set) var result: RunResult?
    private(set) var message: StatusMessage?
    private(set) var isRunning = false

    private var onDisk: Data?
    private var running: Task<Void, Never>?
    private var saving: Task<Void, Never>?
    private let engine: any Engine

    init(url: URL, engine: any Engine) {
        self.url = url
        self.engine = engine
        load()
    }

    func edit(_ newText: String) {
        guard newText != text else { return }
        text = newText
        message = nil
        saving?.cancel()
        saving = Task {
            try? await Task.sleep(for: Self.saveDelay)
            if !Task.isCancelled { save() }
        }
    }

    /// Returns whether the file on disk now matches the editor.
    @discardableResult
    func save() -> Bool {
        saving?.cancel()
        let new = Data(text.utf8)
        guard new != onDisk else { return true }
        guard onDisk != nil else { return false }  // it could not be read, so it must not be overwritten
        do {
            guard try FileStore.read(url) == onDisk else {
                load()
                message = .note("This file changed outside the Studio, so it was reloaded.")
                return false
            }
            try FileStore.replace(url, with: new)
            onDisk = new
            return true
        } catch {
            message = .error(error.localizedDescription)
            return false
        }
    }

    func run() {
        guard !isRunning, save() else { return }
        isRunning = true
        result = nil
        message = nil
        running = Task {
            defer { isRunning = false }
            do {
                // `./` keeps a name starting with a dash from being read as an option.
                let new = try await engine.run(script: "./" + url.lastPathComponent, in: url.deletingLastPathComponent())
                result = RunResult(output: String(new.output.suffix(Self.outputLimit)), error: new.error)
            } catch where Task.isCancelled {
                message = .note("Stopped.")
            } catch {
                message = .error(error.localizedDescription)
            }
        }
    }

    func stop() { running?.cancel() }

    func close() {
        save()
        stop()
    }

    func fileMayHaveChanged() {
        guard let new = try? FileStore.read(url), new != onDisk else { return }
        saving?.cancel()
        load()
    }

    private func load() {
        do {
            let bytes = try FileStore.read(url)
            guard let decoded = String(data: bytes, encoding: .utf8) else {
                message = .error("This file is not valid UTF-8.")
                return
            }
            onDisk = bytes
            text = decoded
        } catch {
            message = .error(error.localizedDescription)
        }
    }

    /// Waits until the script has finished. For tests.
    func settle() async { await running?.value }
}
