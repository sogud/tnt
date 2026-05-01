import Foundation

public enum FileEditApplier {
    public enum ApplyError: Error, CustomStringConvertible, Sendable, Equatable {
        case invalidPath
        case writeFailed(String)

        public var description: String {
            switch self {
            case .invalidPath: return "Invalid file path"
            case .writeFailed(let m): return "Write failed: \(m)"
            }
        }
    }

    // MVP: treat patch as full file contents. Future: support unified diff.
    public static func applyReplace(path: String, newContents: String) throws {
        guard !path.isEmpty else { throw ApplyError.invalidPath }
        let url = URL(fileURLWithPath: path)
        do {
            try newContents.data(using: .utf8)?.write(to: url, options: [.atomic])
        } catch {
            throw ApplyError.writeFailed(String(describing: error))
        }
    }
}

