import Foundation
import Testing

@testable import BenchCore

private struct Offline: ReviewTransport {
    func pull(after: Cursor?) async throws -> Delta { throw Refusal("offline") }
    func push(_ reply: Reply) async throws { throw Refusal("offline") }
}
private struct LostAck: ReviewTransport {
    let link: LocalTransport
    func pull(after cursor: Cursor?) async throws -> Delta { try await link.pull(after: cursor) }
    func push(_ reply: Reply) async throws {
        try await link.push(reply)
        throw Refusal("ack lost")
    }
}
@Test func localRoundTripWithLostAck() async throws {
    let owner = try fresh(proof: true)
    let link = LocalTransport(owner: owner)
    let initial = try await Companion().synchronized(using: link)
    #expect(initial.changedCards == 1)
    var phone = initial.replica
    let key = try #require(phone.snapshot?.cards.first?.key)
    try phone.enqueue(key, action: .review, note: "Chegada conferida.")
    let durable = try Wire.encode(phone)
    do {
        _ = try await phone.synchronized(using: Offline())
        Issue.record("Unexpected connection")
    } catch {}
    #expect(try owner.read().requests.isEmpty)
    let restored = try Wire.decode(Companion.self, durable)
    do {
        _ = try await restored.synchronized(using: LostAck(link: link))
        Issue.record("Unexpected acknowledgement")
    } catch {}
    #expect(try owner.read().requests.count == 1)
    let resumed = try await restored.synchronized(using: link)
    #expect(resumed.acknowledged == 1 && resumed.changedCards == 0 && resumed.replica.pending.isEmpty)
    #expect(try owner.read(audit: true).requests.count == 1)
    #expect(try owner.read().grants.isEmpty)
}
@Test func revokedWhileOffline() async throws {
    let owner = try fresh(proof: true)
    let key = try #require(owner.read().cards["atlas"]?.key)
    let link = LocalTransport(owner: owner)
    try owner.record(.grant(key, .review, seconds: 600), id: "private-grant")
    let original = try await Companion().synchronized(using: link).replica
    #expect(original.snapshot?.decisions?.first?.status == .open)
    let text = String(decoding: try Wire.encode(original), as: UTF8.self)
    #expect(!text.contains("private-grant"))
    try owner.record(.revoke("private-grant"))
    let latest = try await original.synchronized(using: link)
    #expect(latest.changedCards == 0)
    #expect(latest.replica.snapshot?.decisions?.first?.status == .revoked)
    rejects { try owner.record(.consume("private-grant", key, .review)) }
    let stale = try await link.pull(after: original.snapshot.map(Cursor.init))
    rejects { _ = try stale.applying(to: latest.replica) }
}
@Test func conflictDoesNotRebaseOrBlockUnrelatedFeedback() async throws {
    let owner = try fresh(proof: true)
    let other = Revision("index", "2.0", ref.sha)
    try owner.record(.plan(other, title: "Index", goal: "Find content"))
    try owner.record(.evidence(Proof(other, .mac, .passed, 1, 0, started: 901, ended: 992)))
    let link = LocalTransport(owner: owner)
    var phone = try await Companion().synchronized(using: link).replica
    for card in try #require(phone.snapshot?.cards) {
        try phone.enqueue(#require(card.key), action: .retest, note: "Recheck")
    }
    try owner.record(.plan(Revision("atlas", "1.1", ref.sha), title: "Atlas 2", goal: "Review again"))
    let result = try await phone.synchronized(using: link)
    #expect(result.changedCards == 1)
    #expect(result.conflicts == [phone.pending[0].id])
    #expect(result.acknowledged == 1 && result.replica.pending.count == 1)
    #expect(try owner.read().requests.first?.key.revision.stream == "index")
    #expect(result.replica.pending.first?.key.revision.version == "1.0")
    let unchanged = try await result.replica.synchronized(using: link)
    #expect(unchanged.changedCards == 0 && unchanged.acknowledged == 0)
}
@Test func rejectDifferentWorkspace() async throws {
    let owner = try fresh(proof: true)
    let phone = try await Companion().synchronized(using: LocalTransport(owner: owner)).replica
    let second = try Journal(FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    try second.record(plan, id: "independent")
    do {
        _ = try await phone.synchronized(using: LocalTransport(owner: second))
        Issue.record("Switched workspace silently")
    } catch {}
}
