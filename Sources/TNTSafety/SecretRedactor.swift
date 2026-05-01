import Foundation

public struct SecretRedactor: Sendable, Equatable {
    public struct Result: Sendable, Equatable {
        public var redactedText: String
        public var redactionCount: Int
    }

    public init() {}

    public func redact(_ text: String) -> Result {
        guard !text.isEmpty else { return Result(redactedText: text, redactionCount: 0) }

        var redacted = text
        var count = 0

        // Common token-like patterns; intentionally conservative.
        let patterns: [String] = [
            #"(?i)\b(ghp_[A-Za-z0-9]{20,})\b"#, // GitHub token
            #"\b(sk-[A-Za-z0-9]{16,})\b"#, // OpenAI-style key
            #"(?i)\b(xox[baprs]-[A-Za-z0-9-]{20,})\b"#, // Slack token
            #"(?i)\b(aws_secret_access_key)\s*=\s*([A-Za-z0-9/+=]{20,})\b"#,
            #"(?i)\b(aws_access_key_id)\s*=\s*([A-Z0-9]{16,})\b"#,
            #"(?i)\b(password|passwd|pwd|token|secret|api_key|apikey)\s*[:=]\s*([^\s\"']{6,})"#
        ]

        for pattern in patterns {
            do {
                let regex = try NSRegularExpression(pattern: pattern, options: [])
                let matches = regex.matches(in: redacted, range: NSRange(redacted.startIndex..., in: redacted))
                if matches.isEmpty { continue }

                // Replace from back to front to keep ranges stable.
                for m in matches.reversed() {
                    if m.numberOfRanges >= 3, let range2 = Range(m.range(at: 2), in: redacted) {
                        redacted.replaceSubrange(range2, with: "<redacted>")
                        count += 1
                    } else if let range1 = Range(m.range(at: 1), in: redacted) {
                        redacted.replaceSubrange(range1, with: "<redacted>")
                        count += 1
                    }
                }
            } catch {
                continue
            }
        }

        return Result(redactedText: redacted, redactionCount: count)
    }
}

