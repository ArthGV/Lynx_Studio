import Foundation
import Testing

@testable import LynxStudio

let filter = "data: where data 'price' > 100"

@MainActor @Suite(.timeLimit(.minutes(1))) struct DataDocumentTests {
    let project: URL
    let sales: URL
    let original: String

    init() throws {
        project = try makeProject()
        sales = project.appending(path: "sales.csv")
        original = try text(sales)
    }

    func open(typing body: String? = nil, engine: any Engine = realEngine) async -> DataDocument {
        let document = DataDocument(url: sales, engine: engine, delay: .zero)
        await document.settle()
        if let body {
            document.edit(body)
            await document.settle()
        }
        return document
    }

    @Test func openingShowsTheFile() async {
        let document = await open()
        #expect(document.saved?.typeName == "Table")
        #expect(!document.canApply && !document.canUndo && document.message == nil)
    }

    @Test func previewingWritesNothing() async throws {
        let document = await open(typing: filter)
        #expect(document.canApply && document.result != document.saved)
        #expect(try text(sales) == original)
    }

    @Test func applyThenUndo() async throws {
        let document = await open(typing: filter)
        document.apply()
        await document.settle()
        #expect(try text(sales).split(separator: "\n").count == 6)
        #expect(document.script.isEmpty && document.canUndo && document.message == .note("Saved."))

        document.undo()
        await document.settle()
        #expect(try text(sales) == original)
        #expect(!document.canUndo)
    }

    @Test func anErrorKeepsTheLastGoodResult() async {
        let document = await open(typing: filter)
        let good = document.result
        document.edit("data: where data 'price' >")
        #expect(!document.canApply)
        await document.settle()
        #expect(document.result == good && document.errorLine == 1 && document.hasFailed && !document.canApply)
    }

    @Test func applyRefusesAFileThatChanged() async throws {
        let document = await open(typing: filter)
        try Data("id,price\n1,500\n2,1\n".utf8).write(to: sales)
        document.apply()
        await document.settle()
        #expect(try text(sales) == "id,price\n1,500\n2,1\n")
        #expect(document.script.body == filter && document.canApply)  // ready again, on the new version
    }

    @Test func undoRefusesAFileThatChanged() async throws {
        let document = await open(typing: filter)
        document.apply()
        await document.settle()
        try Data("id\n1\n".utf8).write(to: sales)
        document.undo()
        #expect(try text(sales) == "id\n1\n")
    }

    @Test func aResultThatCannotBeSavedCannotBeApplied() async {
        let document = await open(typing: "data: where data 'price' > 9999")
        #expect(document.hasChanges && !document.canApply && document.hasFailed)
    }

    @Test func aLateAnswerIsIgnored() async throws {
        let slow = "slow"
        let opened = try contractReply("table_open"), filtered = try contractReply("table_filter")
        let engine = FakeEngine { request in
            guard request.source.hasSuffix(slow) else { return request.source.hasSuffix("\n") ? opened : filtered }
            try? await Task.sleep(for: .milliseconds(100))  // ignores cancelling, like an answer already on its way
            return try contractReply("simple_value")
        }
        let document = await open(engine: engine)
        document.edit(slow)
        try await Task.sleep(for: .milliseconds(30))
        document.edit(filter)
        try await Task.sleep(for: .milliseconds(200))
        #expect(document.result == filtered.view)
    }

    @Test func aReloadSurvivesTyping() async throws {
        let document = await open()
        try Data("id\n1\n2\n".utf8).write(to: sales)
        document.fileMayHaveChanged()
        document.edit("// typing at once")
        await document.settle()
        guard case .table(let table) = document.saved else { Issue.record("not a table"); return }
        #expect(table.total == 2)
    }

    @Test func renamingKeepsTheResult() async {
        let document = await open(typing: filter)
        document.rename(to: "rows")
        await document.settle()
        #expect(document.canApply && document.script.body == "rows: where rows 'price' > 100")
        document.rename(to: "text")
        #expect(document.hasFailed && document.canApply && document.script.name == "rows")
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ScriptDocumentTests {
    @Test func runsTheEditedText() async throws {
        let url = try makeProject().appending(path: "big_orders.lx")
        let document = ScriptDocument(url: url, engine: realEngine)
        document.edit(">> 1 + 1")
        document.run()
        await document.settle()
        #expect(document.result == RunResult(output: "2\n", error: ""))
        #expect(try text(url) == ">> 1 + 1")
    }

    @Test func showsLynxErrors() async throws {
        let document = ScriptDocument(url: try makeProject().appending(path: "big_orders.lx"), engine: realEngine)
        document.edit(">> nope")
        document.run()
        await document.settle()
        #expect(document.result?.error == "NameError on line 1: 'nope' is not defined")
    }

    @Test func stops() async throws {
        let document = ScriptDocument(url: try makeProject().appending(path: "big_orders.lx"), engine: realEngine)
        document.edit("loop true\n  a: 1")
        document.run()
        try await Task.sleep(for: .milliseconds(200))
        document.stop()
        await document.settle()
        #expect(!document.isRunning && document.message == .note("Stopped."))
    }

    @Test func neverOverwritesAnOutsideChange() throws {
        let url = try makeProject().appending(path: "big_orders.lx")
        let document = ScriptDocument(url: url, engine: realEngine)
        document.edit("mine")
        try Data("theirs".utf8).write(to: url)
        #expect(!document.save())
        #expect(try text(url) == "theirs" && document.text == "theirs")
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct WorkspaceTests {
    func open(_ name: String) throws -> (Workspace, DataDocument) {
        let workspace = Workspace(engine: realEngine)
        workspace.open(try makeProject())
        workspace.select(try #require(workspace.tree.first { $0.name == name }))
        guard case .data(let document) = workspace.current else { throw CancellationError() }
        return (workspace, document)
    }

    @Test func applyAsCreatesAndOpensANewFile() async throws {
        let (workspace, document) = try open("sales.csv")
        let original = try text(document.url)
        workspace.mode = .script
        document.edit(filter)
        await document.settle()
        workspace.ask(.applyAs, for: document)
        let request = try #require(workspace.newFile)
        #expect(request.name.stem == "sales_edited")
        try workspace.create(request)
        #expect(workspace.selection?.lastPathComponent == "sales_edited.csv" && workspace.mode == .view && workspace.newFile == nil)
        #expect(try text(document.url) == original && document.canApply)
    }

    @Test func aSavedScriptRunsOnItsOwn() async throws {
        let (workspace, document) = try open("sales.csv")
        document.edit(filter)
        workspace.ask(.saveScript, for: document)
        try workspace.create(try #require(workspace.newFile))
        #expect(workspace.selection == document.url)
        let result = try await realEngine.run(script: "sales.lx", in: document.folder)
        #expect(result.error == "")
    }

    @Test func aDeletedFileCloses() throws {
        let (workspace, document) = try open("team.csv")
        try FileManager.default.removeItem(at: document.url)
        workspace.refresh()
        #expect(workspace.selection == nil && workspace.current == nil)
    }

    @Test func outsideChangesAreNoticed() async throws {
        let (workspace, document) = try open("sales.csv")
        try Data("id\n1\n".utf8).write(to: document.folder.appending(path: "new.csv"))
        for _ in 0..<50 where !workspace.tree.contains(where: { $0.name == "new.csv" }) { try await Task.sleep(for: .milliseconds(100)) }
        #expect(workspace.tree.contains { $0.name == "new.csv" })
    }
}
