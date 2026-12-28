import CryptoKit
import Darwin
import Foundation

public enum Files {
    public static func packageDigest(_ root: URL, name: String) throws -> String {
        try require(slug(name), "Nome inválido.")
        let directory = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else { throw Refusal("Pasta indisponível.") }
        defer { close(directory) }
        let fd = openat(directory, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw Refusal("Pacote indisponível.") }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var info = stat()
        try require(
            fstat(fd, &info) == 0 && (info.st_mode & S_IFMT) == S_IFREG && info.st_nlink == 1
                && (1...2_147_483_648).contains(info.st_size), "Tamanho de pacote inválido.")
        var hash = SHA256()
        var remaining = info.st_size
        while remaining > 0 {
            let data = try file.read(upToCount: min(Int(remaining), 1_048_576)) ?? Data()
            try require(!data.isEmpty, "Pacote incompleto.")
            hash.update(data: data)
            remaining -= Int64(data.count)
        }
        try require(try file.read(upToCount: 1)?.isEmpty != false, "Pacote alterado.")
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // Flat inbox. Never resolve paths supplied inside a receipt.
    public static func read(_ root: URL, name: String) throws -> Data {
        try require(slug(name), "Nome inseguro.")
        let directory = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else { throw Refusal("Pasta indisponível.") }
        defer { close(directory) }
        let fd = openat(directory, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw Refusal("Arquivo ausente ou link simbólico.") }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var info = stat()
        try require(
            fstat(fd, &info) == 0 && (info.st_mode & S_IFMT) == S_IFREG && info.st_size > 0
                && info.st_size <= 8_388_608 && info.st_nlink == 1, "Arquivo inválido.")
        let bytes = try file.read(upToCount: 8_388_609) ?? Data()
        try require(bytes.count == info.st_size, "Arquivo alterado durante leitura.")
        return bytes
    }
}
public struct TestSummary: Decodable, Sendable {
    let result: String
    let passedTests, failedTests, skippedTests, totalTestCount: Int
    let expectedFailures: Int?
    let startTime, finishTime: Double
    public func proof(_ ref: Revision, target: Target) throws -> Proof {
        try require(
            [passedTests, failedTests, skippedTests, totalTestCount, expectedFailures ?? 0]
                .allSatisfy { (0...1_000_000).contains($0) } && (expectedFailures ?? 0) == 0
                && totalTestCount == passedTests + failedTests + skippedTests && startTime > 0
                && finishTime >= startTime && finishTime <= Double(Wire.now + 1), "Resumo inconsistente.")
        let verdict: Outcome
        switch result {
        case "Passed": verdict = .passed
        case "Failed": verdict = .failed
        default: verdict = .inconclusive
        }
        return Proof(
            ref, target, verdict, passedTests, failedTests, skipped: skippedTests,
            started: Int64(startTime), ended: Int64(finishTime))
    }
}

public struct Preflight: Codable, Sendable {
    public let dataBytes, artifactBytes: Int64
    public let busy: Bool
    public var allowed: Bool { min(dataBytes, artifactBytes) >= 10_737_418_240 && !busy }
    public init(dataBytes: Int64, artifactBytes: Int64, busy: Bool) {
        self.dataBytes = dataBytes
        self.artifactBytes = artifactBytes
        self.busy = busy
    }
}

// Review a provider's *declarations*. No network, credentials, archive, serving or install.
public struct DeliveryPlan: Codable, Sendable {
    public enum Provider: String, Codable, Sendable {
        case remoteInstaller, remoteDeploy, iosOTAPlugin, vibe2phone
    }
    public let provider: Provider
    public let transport, distribution, artifact: String
    public let deviceIncluded, signatureChecked, isolatedRoute, publicFallback, portFree: Bool
    public let profileExpires, expires: Int64
    public func check(against card: Card, packageDigest: String, now: Int64 = Wire.now) throws {
        try require(
            transport == "tailscaleServe" && !publicFallback && portFree && isolatedRoute, "Rota recusada.")
        try require(
            ["adHoc", "development"].contains(distribution) && signatureChecked && deviceIncluded && card.canReview
                && artifact == card.key?.artifact && packageDigest == card.proof?.packageSHA256,
            "Assinatura, aparelho ou artefato incompatível.")
        try require(now < expires && expires <= now + 600 && profileExpires > expires, "Prazo fora da política.")
    }
}
