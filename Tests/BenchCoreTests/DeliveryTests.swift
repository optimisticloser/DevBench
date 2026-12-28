import Foundation
import Testing

@testable import BenchCore

private func isolatedOwner() throws -> Journal {
    try Journal(FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
}

@Test func installationRequiresIndependentAudienceReceipt() throws {
    let journal = try isolatedOwner()
    for stage in DeliveryStage.allCases {
        try DeliveryDemo.seed(journal, until: stage)
        let current = try #require(journal.read(audit: true).delivery?.current)
        #expect(current.stage == stage)
        #expect(current.isAvailable(at: Wire.now) == (stage == .available))
        #expect(current.name == (stage == .pending ? "A" : "B"))
        for item in current.receipts {
            #expect(current.receipt(at: item.reference) == item)
        }
    }
    let before = try journal.read()
    try DeliveryDemo.seed(journal, until: .available)
    #expect(try journal.read() == before)
    let last = try #require(before.delivery?.current)
    let at = try #require(last.receipts.last?.observed)
    #expect(!last.isAvailable(at: at + 900))
    #expect(!last.isAvailable(at: at - 1))
    #expect(last.receipt(at: "https://example.invalid") == nil)
    rejects { try DeliveryDemo.seed(journal, until: .processing) }
}

@Test func supersededVisualFeedbackIsOnlyHistory() async throws {
    let owner = try isolatedOwner()
    let start = Wire.now - 300
    let events = try DeliveryDemo.entries(start: start)
    for e in events.prefix(3) { try owner.record(e.change, id: e.id, at: e.at) }
    let link = LocalTransport(owner: owner)
    var phone = Companion()
    try phone.accept(Packet(owner.read(), now: start + 10), now: start + 10)
    let keyA = try #require(phone.snapshot?.delivery?.current?.key)
    try phone.enqueue(keyA, action: .review, note: "De acordo com o desenho de A.", now: start + 25)
    let saved = try Wire.encode(phone)
    // Replace the canned offline message with one actually queued on the replica.
    for e in events.dropFirst(3) {
        if case .request = e.change { continue }
        try owner.record(e.change, id: e.id, at: e.at)
    }
    let reopened = try Wire.decode(Companion.self, saved)
    let result = try await reopened.synchronized(using: link)
    #expect(result.acknowledged == 1 && result.conflicts.isEmpty && result.replica.pending.isEmpty)
    #expect(try owner.importReply(reopened.reply) == 0)
    let board = try owner.read(audit: true)
    let b = try #require(board.delivery?.current)
    let history = try #require(result.replica.snapshot?.delivery?.history.first)
    #expect(history.key == keyA && history.stage == .pending && history.feedback == reopened.pending)
    #expect(!history.isAvailable(at: Wire.now))
    #expect(b.name == "B" && b.feedback.isEmpty && b.isAvailable(at: Wire.now))
    #expect(board.requests.count == 1 && board.grants.isEmpty)
    rejects { try owner.record(.grant(keyA, .review, seconds: 60)) }
    for key in [keyA, b.key] {
        rejects { try owner.record(.consume(reopened.pending[0].id.uuidString, key, .review)) }
    }
    let late = Request(key: keyA, action: .review, note: "Criado após a troca")
    rejects { _ = try owner.importReply(.init(workspace: board.workspace, items: [late])) }
    let oldAction = Request(key: keyA, action: .retest, note: "Repetir", created: start + 25)
    rejects { _ = try owner.importReply(.init(workspace: board.workspace, items: [oldAction])) }
}

@Test func incompatibleReceiptAndGapsFailClosed() throws {
    let now = Wire.now
    var board = try DeliveryDemo.sample(until: .processing, now: now)
    let current = try #require(board.delivery?.current)
    let old = try #require(board.delivery?.history.first)
    func receipt(
        _ key: BindingKey, _ time: Int64, _ signal: String = DeliveryStage.available.signal,
        source: String = DeliveryStage.available.source
    ) -> Change {
        .deliveryReceipt(
            .init(
                id: "new", key: key, stage: .available, source: source, signal: signal,
                observed: time, reference: "bench://receipt/new"))
    }
    for bad in [
        receipt(old.key, now), receipt(current.key, now + 1), receipt(current.key, now - 250),
        receipt(current.key, now, "VALID"), receipt(current.key, now, "VALID/INTERNAL_ONLY"),
        receipt(current.key, now, source: "Arquivo local"),
    ] {
        rejects { try board.apply(Entry(id: "new", at: now, change: bad)) }
    }
    #expect(board.delivery?.current?.stage == .processing)
    var early = try DeliveryDemo.sample(until: .signed, now: now)
    rejects { try early.apply(Entry(id: "new", at: now, change: receipt(current.key, now))) }
    var packet = Packet(try DeliveryDemo.sample(now: now), now: now)
    packet.cards = []
    rejects { try packet.validate(now: now) }
}
@Test func distributionDeltasDoNotResendUnchangedCards() async throws {
    let owner = try isolatedOwner()
    let link = LocalTransport(owner: owner)
    try DeliveryDemo.seed(owner, until: .processing)
    let phone = try await Companion().synchronized(using: link).replica
    try DeliveryDemo.seed(owner, until: .available)
    let update = try await phone.synchronized(using: link)
    #expect(update.changedCards == 0)
    #expect(update.replica.snapshot?.delivery?.current?.stage == .available)
    let proof = try #require(owner.read().cards["atlas"]?.proof)
    try owner.record(.evidence(proof))
    let next = try await update.replica.synchronized(using: link)
    #expect(next.replica.snapshot?.delivery?.current == nil)
    #expect(next.replica.snapshot?.delivery?.history.count == 2)
}
