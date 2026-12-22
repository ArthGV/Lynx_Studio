import Foundation
import Testing

@testable import LynxStudio

@Suite struct SyntaxTests {
    func kinds(_ source: String) -> [Token.Kind] { Tokenizer.tokens(in: source).map(\.kind) }

    @Test func everyKind() {
        #expect(kinds("data: where data 'price' > 10 // note") == [
            .identifier, .symbol, .keyword, .identifier, .text, .symbol, .number, .comment,
        ])
    }

    @Test func rangesAreNotPartOfNames() {
        #expect(Tokenizer.tokens(in: "a_b__c").map(\.string) == ["a_b", "__", "c"])
    }

    @Test func escapedQuotesStayInsideText() {
        #expect(Tokenizer.tokens(in: #"'it\'s' x"#).map(\.string) == [#"'it\'s'"#, "x"])
    }

    @Test func anUnclosedQuoteStopsAtItsLine() {
        #expect(Tokenizer.tokens(in: "a 'b\nc 'd'").map(\.string) == ["a", "b", "c", "'d'"])
    }

    @Test func blockComments() {
        #expect(kinds("/// a\nb\nc ///\nd") == [.comment, .comment, .comment, .identifier])
        #expect(kinds("///x///\nstill inside") == [.comment, .comment])
    }
}

@Suite struct LiveScriptTests {
    func script(_ body: String, file: String = "sales.csv") -> LiveScript {
        var script = LiveScript(file: file)
        script.body = body
        return script
    }

    @Test func startsWithTheFixedLine() {
        #expect(script("x").source == "data: read 'sales.csv'\nx")
        #expect(script("", file: "it's.csv").source == "data: read 'it\\'s.csv'\n")
    }

    @Test func renamingSkipsTextAndComments() {
        var live = script("data: where data 'data' > 1 // data\ndatabase: data")
        #expect(live.rename(to: "sales") == nil)
        #expect(live.body == "sales: where sales 'data' > 1 // data\ndatabase: sales")
        #expect(live.source.hasPrefix("sales: read"))
    }

    @Test(arguments: ["", "2x", "a b", "a__b", "été", "text", "big", "x-y"])
    func badNamesChangeNothing(name: String) {
        var live = script("big: data")
        #expect(live.rename(to: name) != nil)
        #expect(live == script("big: data"))
    }

    @Test func errorLinesSkipTheFixedLine() {
        #expect(script("").editorLine(3) == 2)
        #expect(script("").editorLine(1) == nil)
        #expect(script("").editorLine(nil) == nil)
    }
}
