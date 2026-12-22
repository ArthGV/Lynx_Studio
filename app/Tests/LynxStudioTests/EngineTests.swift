import Foundation
import Testing

@testable import LynxStudio

@Suite struct ContractTests {
    @Test func everyCaseDecodes() throws {
        let folder = repository.appending(path: "contract/cases")
        let cases = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        #expect(!cases.isEmpty)
        for url in cases { _ = try JSONDecoder().decode(PreviewReply.self, from: Data(contentsOf: url)) }
    }

    @Test func detailsSurvive() throws {
        guard case .table(let table) = try contractReply("table_filter").view else { Issue.record("not a table"); return }
        #expect(table.total == 5)
        #expect(table.rows.filter { $0.change == .removed }.count == 5)
        guard case .map(let map) = try contractReply("map_edit").view else { Issue.record("not a map"); return }
        #expect(map.entries.last?.entries?.map(\.change) == [.same, .changed])
        #expect(try contractReply("script_error").error?.text == "SyntaxError on line 2: unexpected NEWLINE")
        #expect(try contractReply("simple_value").view?.typeName == "Number")
    }
}

@Suite struct PythonEngineTests {
    func request(_ body: String) -> PreviewRequest {
        PreviewRequest(file: "sales.csv", name: "data", source: "data: read 'sales.csv'\n\(body)")
    }

    @Test func previews() async throws {
        let reply = try await realEngine.preview(request("data: where data 'price' > 100"), in: samples)
        #expect(try reply == contractReply("table_filter"))
    }

    @Test(.timeLimit(.minutes(1))) func anEndlessLoopTimesOut() async throws {
        var engine = realEngine
        engine.timeout = .milliseconds(500)
        await #expect(throws: EngineFailure.tooSlow) { _ = try await engine.preview(request("loop true\n  a: 1"), in: samples) }
    }

    @Test(.timeLimit(.minutes(1))) func cancellingStopsTheProcess() async throws {
        let folder = try makeProject()
        try Data("loop true\n  a: 1\n".utf8).write(to: folder.appending(path: "loop.lx"))
        let task = Task { try await realEngine.run(script: "loop.lx", in: folder) }
        try await Task.sleep(for: .milliseconds(300))
        task.cancel()
        await #expect(throws: CancellationError.self) { _ = try await task.value }
    }

    @Test(.timeLimit(.minutes(1))) func longOutputDoesNotBlock() async throws {
        let folder = try makeProject()
        try Data("loop i: 1__20000\n  >> 'a fairly long line of text'\n".utf8).write(to: folder.appending(path: "long.lx"))
        let result = try await realEngine.run(script: "long.lx", in: folder)
        #expect(result.error == "")
        #expect(result.output.utf8.count > 200_000)
    }

    @Test func aMissingInstallationIsExplained() async {
        let engine = PythonEngine(python: URL(filePath: "/nowhere/python"))
        await #expect(throws: EngineFailure.notInstalled) { _ = try await engine.preview(request(""), in: samples) }
    }
}
