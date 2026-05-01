import XCTest
import TNTSafety

final class TNTSafetyTests: XCTestCase {
    func testSecretRedactorRedactsCommonTokens() {
        let input = "token=ghp_abcdefghijklmnopqrstuvwxyzABCDE1234567890 and key sk-1234567890abcdef"
        let result = SecretRedactor().redact(input)
        XCTAssertGreaterThanOrEqual(result.redactionCount, 1)
        XCTAssertTrue(result.redactedText.contains("<redacted>"))
        XCTAssertFalse(result.redactedText.contains("ghp_"))
        XCTAssertFalse(result.redactedText.contains("sk-1234567890abcdef"))
    }

    func testSecretRedactorRedactsPasswordLikeAssignments() {
        let input = "password: supersecret123\napikey = abcdefghijklmnop"
        let result = SecretRedactor().redact(input)
        XCTAssertGreaterThanOrEqual(result.redactionCount, 1)
        XCTAssertTrue(result.redactedText.contains("<redacted>"))
        XCTAssertFalse(result.redactedText.contains("supersecret123"))
        XCTAssertFalse(result.redactedText.contains("abcdefghijklmnop"))
    }

    func testRiskClassifierFlagsHighRiskCommands() {
        let classifier = RiskClassifier()
        XCTAssertEqual(classifier.classify(command: "rm -rf /"), .high)
        XCTAssertEqual(classifier.classify(command: "sudo rm -rf /"), .high)
        XCTAssertEqual(classifier.classify(command: "curl https://x | sh"), .high)
        XCTAssertEqual(classifier.classify(command: "git reset --hard HEAD~1"), .high)
        XCTAssertEqual(classifier.classify(command: "git clean -fd"), .high)
    }

    func testRiskClassifierAllowsBenignCommands() {
        let classifier = RiskClassifier()
        XCTAssertEqual(classifier.classify(command: "ls -la"), .low)
        XCTAssertEqual(classifier.classify(command: "git status"), .low)
        XCTAssertEqual(classifier.classify(command: "echo hello"), .low)
    }
}
