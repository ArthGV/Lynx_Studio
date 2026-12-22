import Foundation
import Testing

@testable import LynxStudio

@Suite struct FilesTests {
    @Test func theTreeShowsEveryFileThatIsNotHidden() throws {
        let folder = try makeProject()
        try FileManager.default.createDirectory(at: folder.appending(path: "zed"), withIntermediateDirectories: true)
        for name in ["zed/deep.csv", ".hidden.csv", "photo.png"] { try Data("a\n1\n".utf8).write(to: folder.appending(path: name)) }

        let tree = FileTree.scan(folder)
        #expect(tree.map(\.name) == ["zed", "big_orders.lx", "photo.png", "regions.csv", "report.yaml", "sales.csv", "team.csv"])
        #expect(tree[0].children?.map(\.name) == ["deep.csv"])
        #expect(tree.dropFirst().map(\.content) == [.script, nil, .array, .map, .table, .graph])
        #expect(tree.filter { $0.kind == nil }.map(\.name) == ["zed", "photo.png"])
    }

    @Test(arguments: [
        ("north", "north.csv"), ("north.csv", "north.csv"), ("sales.2024", "sales.2024.csv"), (" a ", "a.csv"),
    ])
    func newNames(typed: String, expected: String) throws {
        let name = NewFileName(folder: try makeProject(), kind: .csv, stem: typed)
        #expect(name.problem == nil)
        #expect(name.url.lastPathComponent == expected)
    }

    @Test(arguments: ["", "  ", ".csv", ".x", "a/b", "a'b", "a:b", "sales", "sales.csv"])
    func refusedNames(typed: String) throws {
        #expect(NewFileName(folder: try makeProject(), kind: .csv, stem: typed).problem != nil)
    }

    @Test func suggestionsAreFree() throws {
        let folder = try makeProject()
        #expect(NewFileName.suggestion("sales", kind: .csv, in: folder).stem == "sales_2")
        #expect(NewFileName.suggestion("sales", kind: .lx, in: folder).stem == "sales")
    }

    @Test func creatingNeverOverwrites() throws {
        let file = try makeProject().appending(path: "sales.csv")
        let before = try text(file)
        #expect(throws: (any Error).self) { try FileStore.create(file, with: Data("x".utf8)) }
        #expect(try text(file) == before)
    }
}
