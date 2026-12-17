import XCTest
import Foundation
@testable import SynapseCore

// Wire-format coverage for the HTTP AI clients: request encoding and response
// parsing. No network — these exercise AIWire directly.

final class AIWireTests: XCTestCase {

    private func data(_ json: String) -> Data { Data(json.utf8) }

    // MARK: - Request encoding

    func testRequestEncodesSnakeCaseMaxTokensAndMessages() throws {
        let body = AIWire.ChatRequest(
            model: "m",
            messages: [.init(role: "user", content: "hi")],
            maxTokens: 42
        )
        let encoded = try JSONEncoder().encode(body)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])

        XCTAssertEqual(object["model"] as? String, "m")
        XCTAssertEqual(object["max_tokens"] as? Int, 42)
        XCTAssertNil(object["maxTokens"], "camelCase key must not leak onto the wire")
        let messages = try XCTUnwrap(object["messages"] as? [[String: String]])
        XCTAssertEqual(messages, [["role": "user", "content": "hi"]])
    }

    // MARK: - OpenAI responses

    func testOpenAIParsesFirstChoiceContent() {
        let json = #"{"choices":[{"message":{"role":"assistant","content":"hello"}}],"usage":{"total_tokens":3}}"#
        XCTAssertEqual(AIWire.parseOpenAI(data(json)), "hello")
    }

    func testOpenAINullContentIsParseFailure() {
        let json = #"{"choices":[{"message":{"role":"assistant","content":null}}]}"#
        XCTAssertNil(AIWire.parseOpenAI(data(json)))
    }

    func testOpenAIEmptyChoicesIsParseFailure() {
        XCTAssertNil(AIWire.parseOpenAI(data(#"{"choices":[]}"#)))
    }

    func testOpenAIWrongShapeAndGarbageAreParseFailures() {
        XCTAssertNil(AIWire.parseOpenAI(data(#"{"content":[{"text":"x"}]}"#)))
        XCTAssertNil(AIWire.parseOpenAI(data("not json")))
        XCTAssertNil(AIWire.parseOpenAI(Data()))
    }

    // MARK: - Anthropic responses

    func testAnthropicParsesFirstTextBlock() {
        let json = #"{"id":"x","content":[{"type":"text","text":"hello"}],"stop_reason":"end_turn"}"#
        XCTAssertEqual(AIWire.parseAnthropic(data(json)), "hello")
    }

    func testAnthropicNonTextFirstBlockIsParseFailure() {
        let json = #"{"content":[{"type":"tool_use","id":"t1"},{"type":"text","text":"later"}]}"#
        XCTAssertNil(AIWire.parseAnthropic(data(json)),
                     "only the first block is read, matching the previous behavior")
    }

    func testAnthropicWrongShapeAndGarbageAreParseFailures() {
        XCTAssertNil(AIWire.parseAnthropic(data(#"{"content":[]}"#)))
        XCTAssertNil(AIWire.parseAnthropic(data(#"{"choices":[]}"#)))
        XCTAssertNil(AIWire.parseAnthropic(data("not json")))
    }
}
