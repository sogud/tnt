import Foundation

public struct ACPRegistryPlatform: Sendable, Equatable {
    public var identifier: String

    public init(identifier: String) {
        self.identifier = identifier
    }

    public static var current: ACPRegistryPlatform {
        #if os(macOS) && arch(arm64)
        return ACPRegistryPlatform(identifier: "darwin-aarch64")
        #elseif os(macOS) && arch(x86_64)
        return ACPRegistryPlatform(identifier: "darwin-x86_64")
        #else
        return ACPRegistryPlatform(identifier: "unsupported")
        #endif
    }
}

public struct ACPRegistryBinaryDistribution: Codable, Sendable, Equatable {
    public var archive: String
    public var cmd: String

    public init(archive: String, cmd: String) {
        self.archive = archive
        self.cmd = cmd
    }
}

public struct ACPRegistryNPXDistribution: Codable, Sendable, Equatable {
    public var package: String

    public init(package: String) {
        self.package = package
    }
}

public struct ACPRegistryDistribution: Codable, Sendable, Equatable {
    public var binary: [String: ACPRegistryBinaryDistribution]?
    public var npx: ACPRegistryNPXDistribution?

    public init(binary: [String: ACPRegistryBinaryDistribution]? = nil, npx: ACPRegistryNPXDistribution? = nil) {
        self.binary = binary
        self.npx = npx
    }
}

public struct ACPRegistryAgent: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var version: String
    public var description: String?
    public var repository: String?
    public var authors: [String]?
    public var license: String?
    public var distribution: ACPRegistryDistribution

    public init(
        id: String,
        name: String,
        version: String,
        description: String? = nil,
        repository: String? = nil,
        authors: [String]? = nil,
        license: String? = nil,
        distribution: ACPRegistryDistribution
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.description = description
        self.repository = repository
        self.authors = authors
        self.license = license
        self.distribution = distribution
    }

    public func binaryDistribution(for platform: ACPRegistryPlatform = .current) -> ACPRegistryBinaryDistribution? {
        distribution.binary?[platform.identifier]
    }
}

public struct ACPRegistryInstallMetadata: Codable, Sendable, Equatable {
    public var agentID: String
    public var name: String
    public var version: String
    public var platform: String
    public var repository: String?
    public var archive: String
    public var command: String
    public var installedAt: String
}

public struct ACPAgentInstallResult: Sendable, Equatable {
    public var agent: ACPRegistryAgent
    public var platform: ACPRegistryPlatform
    public var installDirectory: String
    public var commandPath: String
    public var metadataPath: String

    public init(agent: ACPRegistryAgent, platform: ACPRegistryPlatform, installDirectory: String, commandPath: String, metadataPath: String) {
        self.agent = agent
        self.platform = platform
        self.installDirectory = installDirectory
        self.commandPath = commandPath
        self.metadataPath = metadataPath
    }

    public var tntAgent: TNTConfig.Agent {
        TNTConfig.Agent(id: "codex", name: "Codex", transport: .stdio, command: commandPath, args: [])
    }
}

public enum ACPRegistryError: Error, CustomStringConvertible, Sendable, Equatable {
    case invalidURL(String)
    case network(String)
    case parse(String)
    case agentNotFound(String)
    case unsupportedPlatform(agentID: String, platform: String)
    case unsupportedArchive(String)
    case installFailed(String)
    case executableMissing(String)

    public var description: String {
        switch self {
        case .invalidURL(let value): return "Invalid registry URL: \(value)"
        case .network(let message): return "Registry network error: \(message)"
        case .parse(let message): return "Registry parse error: \(message)"
        case .agentNotFound(let id): return "Registry agent not found: \(id)"
        case .unsupportedPlatform(let agentID, let platform): return "Agent '\(agentID)' has no distribution for \(platform)"
        case .unsupportedArchive(let archive): return "Unsupported adapter archive: \(archive)"
        case .installFailed(let message): return "Adapter install failed: \(message)"
        case .executableMissing(let path): return "Installed adapter executable missing: \(path)"
        }
    }
}

public final class ACPRegistryClient:  Sendable {
    public static let defaultIndexURL = URL(string: "https://cdn.agentclientprotocol.com/registry/v1/latest/registry.json")!
    public static let defaultRawAgentBaseURL = URL(string: "https://raw.githubusercontent.com/agentclientprotocol/registry/main/")!

    private let indexURL: URL
    private let rawAgentBaseURL: URL
    private let urlSession: URLSession

    public init(
        indexURL: URL = ACPRegistryClient.defaultIndexURL,
        rawAgentBaseURL: URL = ACPRegistryClient.defaultRawAgentBaseURL,
        urlSession: URLSession = .shared
    ) {
        self.indexURL = indexURL
        self.rawAgentBaseURL = rawAgentBaseURL
        self.urlSession = urlSession
    }

    public func fetchAgents() async throws -> [ACPRegistryAgent] {
        let data = try await loadData(from: indexURL)
        return try Self.decodeAgents(data: data)
    }

    public func fetchAgent(id: String) async throws -> ACPRegistryAgent {
        if let agent = try await fetchAgents().first(where: { $0.id == id }) {
            return agent
        }
        let url = rawAgentBaseURL.appendingPathComponent(id).appendingPathComponent("agent.json")
        let data = try await loadData(from: url)
        let agent = try Self.decodeAgent(data: data)
        guard agent.id == id else { throw ACPRegistryError.agentNotFound(id) }
        return agent
    }

    public static func decodeAgent(data: Data) throws -> ACPRegistryAgent {
        do {
            return try JSONDecoder().decode(ACPRegistryAgent.self, from: data)
        } catch {
            throw ACPRegistryError.parse(error.localizedDescription)
        }
    }

    public static func decodeAgents(data: Data) throws -> [ACPRegistryAgent] {
        let decoder = JSONDecoder()
        if let wrapper = try? decoder.decode(ACPRegistryIndex.self, from: data) {
            return wrapper.agents
        }
        if let array = try? decoder.decode([ACPRegistryAgent].self, from: data) {
            return array
        }
        if let map = try? decoder.decode([String: ACPRegistryAgent].self, from: data) {
            return map.values.sorted { $0.id < $1.id }
        }
        throw ACPRegistryError.parse("Unsupported registry index format")
    }

    private func loadData(from url: URL) async throws -> Data {
        if url.isFileURL {
            do { return try Data(contentsOf: url) } catch { throw ACPRegistryError.network(error.localizedDescription) }
        }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw ACPRegistryError.network("HTTP \(http.statusCode) from \(url.absoluteString)")
            }
            return data
        } catch let error as ACPRegistryError {
            throw error
        } catch {
            throw ACPRegistryError.network(error.localizedDescription)
        }
    }
}

private struct ACPRegistryIndex: Codable {
    var agents: [ACPRegistryAgent]
}

public final class ACPAgentInstaller: @unchecked Sendable {
    public let installRoot: URL
    private let fileManager: FileManager

    public init(installRoot: URL = ACPAgentInstaller.defaultInstallRoot(), fileManager: FileManager = .default) {
        self.installRoot = installRoot
        self.fileManager = fileManager
    }

    public static func defaultInstallRoot(fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("TNT/Agents", isDirectory: true)
    }

    public func installedSearchDirectories(platform: ACPRegistryPlatform = .current) -> [String] {
        guard let agentDirs = try? fileManager.contentsOfDirectory(at: installRoot, includingPropertiesForKeys: nil) else { return [] }
        var dirs: [String] = []
        for agentDir in agentDirs {
            guard let versionDirs = try? fileManager.contentsOfDirectory(at: agentDir, includingPropertiesForKeys: nil) else { continue }
            for versionDir in versionDirs {
                let platformDir = versionDir.appendingPathComponent(platform.identifier, isDirectory: true)
                var isDir: ObjCBool = false
                if fileManager.fileExists(atPath: platformDir.path, isDirectory: &isDir), isDir.boolValue {
                    dirs.append(platformDir.path)
                }
            }
        }
        return dirs.sorted()
    }

    public func install(agent: ACPRegistryAgent, platform: ACPRegistryPlatform = .current) async throws -> ACPAgentInstallResult {
        guard let distribution = agent.binaryDistribution(for: platform) else {
            throw ACPRegistryError.unsupportedPlatform(agentID: agent.id, platform: platform.identifier)
        }
        guard let archiveURL = URL(string: distribution.archive) else {
            throw ACPRegistryError.invalidURL(distribution.archive)
        }

        let finalDir = installRoot
            .appendingPathComponent(agent.id, isDirectory: true)
            .appendingPathComponent(agent.version, isDirectory: true)
            .appendingPathComponent(platform.identifier, isDirectory: true)
        let metadataPath = finalDir.appendingPathComponent("install.json")
        let tempRoot = installRoot.appendingPathComponent(".tmp-\(UUID().uuidString)", isDirectory: true)
        let archiveFile = tempRoot.appendingPathComponent(archiveURL.lastPathComponent)

        do {
            try fileManager.createDirectory(at: tempRoot, withIntermediateDirectories: true)
            let archiveData = try await loadArchive(from: archiveURL)
            try archiveData.write(to: archiveFile, options: [.atomic])
            try extract(archive: archiveFile, into: tempRoot)

            let stagedExecutable = try locateExecutable(cmd: distribution.cmd, root: tempRoot)
            try makeExecutable(stagedExecutable)
            guard fileManager.isExecutableFile(atPath: stagedExecutable.path) else {
                throw ACPRegistryError.executableMissing(stagedExecutable.path)
            }

            let metadata = ACPRegistryInstallMetadata(
                agentID: agent.id,
                name: agent.name,
                version: agent.version,
                platform: platform.identifier,
                repository: agent.repository,
                archive: distribution.archive,
                command: normalizedCommand(distribution.cmd),
                installedAt: ISO8601DateFormatter().string(from: Date())
            )
            let metadataData = try JSONEncoder().encode(metadata)
            try metadataData.write(to: tempRoot.appendingPathComponent("install.json"), options: [.atomic])

            try fileManager.createDirectory(at: finalDir.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: finalDir.path) {
                try fileManager.removeItem(at: finalDir)
            }
            try fileManager.moveItem(at: tempRoot, to: finalDir)

            let commandPath = finalDir.appendingPathComponent(normalizedCommand(distribution.cmd)).path
            guard fileManager.isExecutableFile(atPath: commandPath) else {
                throw ACPRegistryError.executableMissing(commandPath)
            }
            return ACPAgentInstallResult(
                agent: agent,
                platform: platform,
                installDirectory: finalDir.path,
                commandPath: commandPath,
                metadataPath: metadataPath.path
            )
        } catch let error as ACPRegistryError {
            try? fileManager.removeItem(at: tempRoot)
            throw error
        } catch {
            try? fileManager.removeItem(at: tempRoot)
            throw ACPRegistryError.installFailed(error.localizedDescription)
        }
    }

    private func loadArchive(from url: URL) async throws -> Data {
        if url.isFileURL {
            do { return try Data(contentsOf: url) } catch { throw ACPRegistryError.network(error.localizedDescription) }
        }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw ACPRegistryError.network("HTTP \(http.statusCode) from \(url.absoluteString)")
            }
            return data
        } catch let error as ACPRegistryError {
            throw error
        } catch {
            throw ACPRegistryError.network(error.localizedDescription)
        }
    }

    private func extract(archive: URL, into directory: URL) throws {
        let name = archive.lastPathComponent.lowercased()
        if name.hasSuffix(".tar.gz") || name.hasSuffix(".tgz") {
            try run("/usr/bin/tar", args: ["-xzf", archive.path, "-C", directory.path])
            return
        }
        if name.hasSuffix(".zip") {
            try run("/usr/bin/unzip", args: ["-q", archive.path, "-d", directory.path])
            return
        }
        throw ACPRegistryError.unsupportedArchive(archive.lastPathComponent)
    }

    private func locateExecutable(cmd: String, root: URL) throws -> URL {
        let relative = normalizedCommand(cmd)
        let direct = root.appendingPathComponent(relative)
        if fileManager.fileExists(atPath: direct.path) {
            return direct
        }
        let targetName = URL(fileURLWithPath: relative).lastPathComponent
        if let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) {
            for case let url as URL in enumerator where url.lastPathComponent == targetName {
                return url
            }
        }
        throw ACPRegistryError.executableMissing(direct.path)
    }

    private func normalizedCommand(_ cmd: String) -> String {
        var value = cmd
        while value.hasPrefix("./") { value.removeFirst(2) }
        return value
    }

    private func makeExecutable(_ url: URL) throws {
        let attrs = try fileManager.attributesOfItem(atPath: url.path)
        let current = (attrs[.posixPermissions] as? NSNumber)?.intValue ?? 0o755
        try fileManager.setAttributes([.posixPermissions: NSNumber(value: current | 0o755)], ofItemAtPath: url.path)
    }

    private func run(_ launchPath: String, args: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = args
        let pipe = Pipe()
        process.standardError = pipe
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8) ?? "exit \(process.terminationStatus)"
            throw ACPRegistryError.installFailed(message.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
}
