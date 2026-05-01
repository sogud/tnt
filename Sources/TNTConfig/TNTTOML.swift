import Foundation

public enum TNTTOML {
    public struct Document: Sendable, Equatable {
        public var tables: [String: Table]
        public var arrayTables: [String: [Table]]

        public init(tables: [String: Table] = [:], arrayTables: [String: [Table]] = [:]) {
            self.tables = tables
            self.arrayTables = arrayTables
        }
    }

    public struct Table: Sendable, Equatable {
        public var values: [String: Value]

        public init(values: [String: Value] = [:]) {
            self.values = values
        }

        public func string(_ key: String) -> String? {
            switch values[key] {
            case .string(let s): return s
            default: return nil
            }
        }

        public func bool(_ key: String) -> Bool? {
            switch values[key] {
            case .bool(let b): return b
            default: return nil
            }
        }

        public func int(_ key: String) -> Int? {
            switch values[key] {
            case .int(let v): return v
            default: return nil
            }
        }

        public func arrayOfStrings(_ key: String) -> [String]? {
            switch values[key] {
            case .array(let arr):
                var out: [String] = []
                out.reserveCapacity(arr.count)
                for item in arr {
                    guard case .string(let s) = item else { return nil }
                    out.append(s)
                }
                return out
            default:
                return nil
            }
        }
    }

    public enum Value: Sendable, Equatable {
        case string(String)
        case bool(Bool)
        case int(Int)
        case array([Value])
    }

    public enum ParseError: Error, CustomStringConvertible, Sendable, Equatable {
        case message(String)

        public var description: String {
            switch self {
            case .message(let m): return m
            }
        }
    }

    public static func parse(text: String) throws -> Document {
        var tables: [String: Table] = [:]
        var arrayTables: [String: [Table]] = [:]

        var currentTableName: String? = nil
        var currentArrayTableName: String? = nil

        func ensureTable(_ name: String) {
            if tables[name] == nil { tables[name] = Table() }
        }

        func ensureArrayTable(_ name: String) {
            if arrayTables[name] == nil { arrayTables[name] = [] }
        }

        let lines = text.split(whereSeparator: \.isNewline).map(String.init)
        for (rawIndex, rawLine) in lines.enumerated() {
            let lineNo = rawIndex + 1
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") { continue }

            // Remove inline comments (best-effort; doesn't handle # inside quotes).
            let line: String
            if let hashIdx = trimmed.firstIndex(of: "#") {
                line = String(trimmed[..<hashIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                line = trimmed
            }
            if line.isEmpty { continue }

            if line.hasPrefix("[[") && line.hasSuffix("]]") {
                let name = String(line.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { throw ParseError.message("Invalid array table header at line \(lineNo)") }
                ensureArrayTable(name)
                arrayTables[name, default: []].append(Table())
                currentArrayTableName = name
                currentTableName = nil
                continue
            }

            if line.hasPrefix("[") && line.hasSuffix("]") {
                let name = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { throw ParseError.message("Invalid table header at line \(lineNo)") }
                ensureTable(name)
                currentTableName = name
                currentArrayTableName = nil
                continue
            }

            guard let eqIdx = line.firstIndex(of: "=") else {
                throw ParseError.message("Expected key = value at line \(lineNo)")
            }
            let key = String(line[..<eqIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
            let valueText = String(line[line.index(after: eqIdx)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { throw ParseError.message("Empty key at line \(lineNo)") }
            guard !valueText.isEmpty else { throw ParseError.message("Empty value for key '\(key)' at line \(lineNo)") }

            let value = try parseValue(valueText, lineNo: lineNo)

            if let arrayName = currentArrayTableName {
                var arr = arrayTables[arrayName] ?? []
                guard !arr.isEmpty else { throw ParseError.message("Internal error: missing array table '\(arrayName)' at line \(lineNo)") }
                var last = arr.removeLast()
                last.values[key] = value
                arr.append(last)
                arrayTables[arrayName] = arr
            } else {
                let tableName = currentTableName ?? ""
                if tableName.isEmpty {
                    // Root table; accept for MVP but store in "".
                    ensureTable(tableName)
                }
                var table = tables[tableName] ?? Table()
                table.values[key] = value
                tables[tableName] = table
            }
        }

        return Document(tables: tables, arrayTables: arrayTables)
    }

    private static func parseValue(_ text: String, lineNo: Int) throws -> Value {
        if text.hasPrefix("\"") {
            let s = try parseQuotedString(text, lineNo: lineNo)
            return .string(s)
        }
        if text == "true" { return .bool(true) }
        if text == "false" { return .bool(false) }
        if text.hasPrefix("[") {
            return try parseArray(text, lineNo: lineNo)
        }
        if let v = Int(text) {
            return .int(v)
        }
        throw ParseError.message("Unsupported value '\(text)' at line \(lineNo)")
    }

    private static func parseQuotedString(_ text: String, lineNo: Int) throws -> String {
        guard text.hasPrefix("\""), text.hasSuffix("\""), text.count >= 2 else {
            throw ParseError.message("Invalid string at line \(lineNo)")
        }
        let inner = String(text.dropFirst().dropLast())
        var out = ""
        out.reserveCapacity(inner.count)
        var escaped = false
        for ch in inner {
            if escaped {
                switch ch {
                case "n": out.append("\n")
                case "t": out.append("\t")
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                default: out.append(ch)
                }
                escaped = false
            } else if ch == "\\" {
                escaped = true
            } else {
                out.append(ch)
            }
        }
        if escaped {
            throw ParseError.message("Unterminated escape in string at line \(lineNo)")
        }
        return out
    }

    private static func parseArray(_ text: String, lineNo: Int) throws -> Value {
        guard text.hasPrefix("["), text.hasSuffix("]") else {
            throw ParseError.message("Invalid array syntax at line \(lineNo)")
        }
        let inner = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        if inner.isEmpty { return .array([]) }

        var items: [String] = []
        var current = ""
        var inString = false
        var escaped = false

        for ch in inner {
            if inString {
                current.append(ch)
                if escaped {
                    escaped = false
                } else if ch == "\\" {
                    escaped = true
                } else if ch == "\"" {
                    inString = false
                }
                continue
            }

            if ch == "\"" {
                inString = true
                current.append(ch)
                continue
            }

            if ch == "," {
                items.append(current.trimmingCharacters(in: .whitespacesAndNewlines))
                current = ""
                continue
            }

            current.append(ch)
        }
        items.append(current.trimmingCharacters(in: .whitespacesAndNewlines))

        var values: [Value] = []
        values.reserveCapacity(items.count)
        for item in items {
            guard !item.isEmpty else { continue }
            values.append(try parseValue(item, lineNo: lineNo))
        }
        return .array(values)
    }
}

