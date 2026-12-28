import Foundation

/// Projection only. Never send a consumable grant ID or a lease token to a peer.
public struct Decision: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let key: BindingKey
    public let action: Action
    public let status: Grant.Status
    public let expires: Int64
    init(_ grant: Grant) {
        id = Wire.digest(Data(grant.id.utf8))
        key = grant.key
        action = grant.action
        status = grant.status
        expires = grant.expires
    }
}

public struct Cursor: Codable, Equatable, Sendable {
    public let workspace: String
    public let revision: Int64
    public init(_ packet: Packet) {
        workspace = packet.workspace
        revision = packet.revision
    }
}

/// Same Packet schema. Only changed cards (including their images) cross the
/// boundary. Metadata is replaced in full to cover revocations and expired leases.
public struct Delta: Codable, Equatable, Sendable {
    public let base: Cursor?
    public let changes: Packet
    init(board: Board, after cursor: Cursor?, now: Int64) throws {
        let from = cursor?.revision ?? 0
        if let cursor {
            try require(
                cursor.workspace == board.workspace && from > 0 && from <= board.revision,
                "Cursor pertence a outro quadro ou está à frente do diário.")
        }
        base = cursor
        changes = Packet(board, now: now, after: from)
    }
    public func applying(to original: Companion, now: Int64 = Wire.now) throws -> Companion {
        try changes.validateContents(now: now)
        try require(base == original.snapshot.map(Cursor.init), "Resposta fora de ordem.")
        let n = base?.revision ?? 0
        try require(changes.revision >= n && changes.cards.allSatisfy { $0.sequence > n }, "Delta inválido.")
        if let base { try require(changes.workspace == base.workspace, "Quadro divergente.") }
        var byID = Dictionary(uniqueKeysWithValues: (original.snapshot?.cards ?? []).map { ($0.id, $0) })
        for card in changes.cards { byID[card.id] = card }
        var full = changes
        full.cards = byID.values.sorted { $0.id < $1.id }
        var result = original
        try result.accept(full, now: now)
        return result
    }
}

public protocol ReviewTransport: Sendable {
    func pull(after: Cursor?) async throws -> Delta
    func push(_ reply: Reply) async throws
}

/// Isolated local implementation. The wire round trip catches accidental reliance
/// on shared references. It has no endpoint, listener or authentication side effect.
public struct LocalTransport: ReviewTransport {
    private let journal: Journal
    public init(owner: Journal) { journal = owner }
    public func pull(after cursor: Cursor?) async throws -> Delta {
        let delta = try Delta(board: journal.read(), after: cursor, now: Wire.now)
        return try Wire.decode(Delta.self, Wire.encode(delta))
    }
    public func push(_ reply: Reply) async throws {
        _ = try journal.importReply(Wire.decode(Reply.self, Wire.encode(reply)))
    }
}

public struct SyncResult: Sendable {
    public let replica: Companion
    public let conflicts: [UUID]
    public let changedCards: Int
    public let acknowledged: Int
}

extension Companion {
    /// Keep the old replica until this call succeeds and its result is saved.
    /// If delivery succeeded but the acknowledgement was lost, pull deduplicates it.
    public func synchronized(using transport: some ReviewTransport) async throws -> SyncResult {
        let first = try await transport.pull(after: snapshot.map(Cursor.init))
        var next = try first.applying(to: self)
        var count = first.changes.cards.count
        var conflicts = [UUID]()
        let now = Wire.now
        let eligible = next.pending.filter { item in
            let matches = next.snapshot?.cards.contains { $0.key == item.key } == true
            let historicalReview = next.snapshot?.delivery?.history.contains { $0.acceptsHistory(item) } == true
            let valid =
                (matches || historicalReview) && item.created > 0 && item.created <= now
                && now - item.created <= 86400
            if !valid { conflicts.append(item.id) }
            return valid
        }
        if !eligible.isEmpty, let current = next.snapshot {
            try await transport.push(Reply(workspace: current.workspace, items: eligible))
            let ack = try await transport.pull(after: Cursor(current))
            next = try ack.applying(to: next)
            count += ack.changes.cards.count
        }
        return SyncResult(
            replica: next, conflicts: conflicts, changedCards: count,
            acknowledged: pending.count - next.pending.count)
    }
}
