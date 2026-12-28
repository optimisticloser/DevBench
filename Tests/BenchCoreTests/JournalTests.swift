import Foundation
import Testing

@testable import BenchCore

let ref = Revision("atlas", "1.0", String(repeating: "b", count: 40))
let plan = Change.plan(ref, title: "Atlas", goal: "Verify offline")
let success = Proof(ref, .simulator, .passed, 1, 0, started: 900, ended: 990)
func fresh(proof: Bool = false) throws -> Journal {
    let store = try Journal(FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    try store.record(plan, id: "start", at: 1000)
    if proof { try store.record(.evidence(success), at: 1001) }
    return store
}
func rejects(_ body: () throws -> Void) {
    do {
        try body()
        Issue.record("Unexpected success")
    } catch {}
}

@Test func checkpointAndRestart() throws {
    let s = try fresh()
    for n in 1...10 { try s.record(plan, id: "event-\(n)", at: 1001) }
    let r = try Journal(s.folder)
    #expect(try r.read(audit: true).revision == 11)
    let duplicate = try r.record(plan, id: "start", at: 1003)
    #expect(!duplicate)
    rejects { try r.record(.evidence(success), id: "start", at: 1004) }
    rejects { try r.record(plan, at: 900) }
}
@Test func atomicFailure() throws {
    let s = try fresh()
    rejects { try s.batch([("one", plan), ("two", .revoke("missing"))], at: 1005) }
    #expect(try s.read().revision == 1)
}
@Test func race() async throws {
    let s = try fresh()
    let count = await withTaskGroup(of: Bool.self) { group in
        for i in 0..<6 {
            group.addTask {
                (try? s.record(.claim(.xcode, stream: "atlas", holder: "p\(i)", seconds: 20), at: 1001)) == true
            }
        }
        var count = 0
        for await result in group { if result { count += 1 } }
        return count
    }
    #expect(count == 1)
    #expect(try s.read(audit: true).active(1002).count == 1)
}
@Test func recoveryAndFencing() throws {
    let s = try fresh()
    let reserve = Change.claim(.xcode, stream: "atlas", holder: "test", seconds: 10)
    try s.record(reserve, id: "a", at: 1000)
    rejects { try s.record(reserve, id: "b", at: 1009) }
    try Journal(s.folder).record(reserve, id: "b", at: 1010)
    rejects { try s.record(.release(.xcode, token: "a"), at: 1011) }
    try s.record(.claim(.simulator, stream: "atlas", holder: "test", seconds: 30), at: 1011)
    rejects { try s.record(.claim(.instruments, stream: "atlas", holder: "test", seconds: 30), at: 1011) }
    try s.record(.release(.xcode, token: "b"), at: 1011)
}
@Test func noFalseSuccess() throws {
    let s = try fresh()
    for bad in [
        Proof(ref, .mac, .passed, 0, 0, started: 1, ended: 2),
        Proof(ref, .mac, .passed, 1, 1, started: 1, ended: 2),
        Proof(ref, .mac, .passed, 2, 0, skipped: 1, started: 1, ended: 2),
        Proof(ref, .device, .passed, 1, 0, started: 20, ended: 10),
        Proof(ref, .catalog, .passed, 1, 0, started: 20, ended: 2000),
        Proof(Revision("atlas", "1.1", ref.sha), .mac, .passed, 1, 0, started: 1, ended: 2),
        Proof(
            Revision("atlas", "1.0", String(repeating: "a", count: 40)), .mac, .passed, 1, 0, started: 1, ended: 2),
    ] { rejects { try s.record(.evidence(bad), at: 1010) } }
    #expect(try s.read().cards["atlas"]?.proof == nil)
}
@Test func grants() throws {
    let s = try fresh(proof: true)
    let k = try #require(s.read().cards["atlas"]?.key)
    let auth = Change.grant(k, .mockUpload, seconds: 5)
    try s.record(auth, id: "g", at: 1002)
    try s.record(.revoke("g"), at: 1003)
    rejects { try s.record(.consume("g", k, .mockUpload), at: 1004) }
    try s.record(auth, id: "g2", at: 1004)
    rejects { try s.record(.consume("g2", k, .review), at: 1005) }
    try s.record(.consume("g2", k, .mockUpload), at: 1005)
    rejects { try s.record(.consume("g2", k, .mockUpload), at: 1005) }
    try s.record(auth, id: "g3", at: 1006)
    rejects { try s.record(.consume("g3", k, .mockUpload), at: 1011) }
    try s.record(auth, id: "g4", at: 1012)
    try s.record(.evidence(success), at: 1013)
    rejects { try s.record(.consume("g4", k, .mockUpload), at: 1013) }
    #expect(try s.read(audit: true).revision == 9)
}
@Test func offlineRoundTrip() throws {
    let s = try fresh(proof: true)
    let p = Packet(try s.read(), now: 1002)
    var phone = Companion()
    try phone.accept(Wire.decode(Packet.self, Wire.encode(p)), now: 1002)
    let key = try #require(p.cards.first?.key)
    rejects { try phone.enqueue(key, action: .mockUpload, note: "Test", now: 1003) }
    rejects { try phone.enqueue(key, action: .review, note: "Test", now: 1902) }
    try phone.enqueue(key, action: .review, note: "Test", now: 1003)
    let saved = try Wire.encode(phone)
    var reopened = try Wire.decode(Companion.self, saved)
    #expect(reopened.pending.count == 1)
    let item = try #require(reopened.pending.first)
    let count = try s.batch([("reply-" + item.id.uuidString, .request(item))], at: 1004)
    #expect(count == 1)
    #expect(try s.importReply(reopened.reply) == 0)
    #expect(try s.read().grants.isEmpty)
    try reopened.accept(Packet(s.read(), now: 1005), now: 1005)
    #expect(reopened.pending.isEmpty)
    rejects { try reopened.accept(p, now: 1006) }
}
@Test func separateOwner() throws {
    let s = try fresh(proof: true)
    let k = try #require(s.read().cards["atlas"]?.key)
    let item = Request(key: k, action: .retest, note: "Retry")
    rejects { _ = try s.importReply(.init(workspace: "wrong", items: [item])) }
    #expect(try s.importReply(.init(workspace: s.read().workspace, items: [item])) == 1)
    try s.record(plan)
    let new = Request(key: k, action: .review, note: "Old")
    rejects { _ = try s.importReply(.init(workspace: s.read().workspace, items: [new])) }
}
@Test func directoryBoundary() throws {
    let s = try fresh()
    let fm = FileManager.default
    try fm.createSymbolicLink(
        at: s.folder.appendingPathComponent("escape"),
        withDestinationURL: s.folder.appendingPathComponent("board.sqlite"))
    for name in ["../x", "/etc/passwd", "escape", ".", "a/b"] {
        rejects { _ = try Files.read(s.folder, name: name) }
    }
    try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: s.folder.path)
    rejects { _ = try Journal(s.folder) }
}
@Test func gate() {
    let floor: Int64 = 10_737_418_240
    #expect(!Preflight(dataBytes: floor - 1, artifactBytes: floor, busy: false).allowed)
    #expect(!Preflight(dataBytes: floor, artifactBytes: floor - 1, busy: false).allowed)
    #expect(!Preflight(dataBytes: floor, artifactBytes: floor, busy: true).allowed)
    #expect(Preflight(dataBytes: floor, artifactBytes: floor, busy: false).allowed)
}
@Test func sample() throws {
    let b = try Demo.sample()
    #expect(b.ordered.count == 3)
    try Packet(b).validate()
}

@Test func offlineExpiryAndWrongArtifact() throws {
    let s = try fresh(proof: true)
    let key = try #require(s.read().cards["atlas"]?.key)
    let workspace = try s.read().workspace
    let expired = Request(key: key, action: .retest, note: "Test", created: Wire.now - 86401)
    rejects { _ = try s.importReply(.init(workspace: workspace, items: [expired])) }
    let forged = BindingKey(
        revision: key.revision, artifact: String(repeating: "0", count: 64), sequence: key.sequence)
    rejects { try s.record(.grant(forged, .review, seconds: 10)) }
    let future = Request(key: key, action: .review, note: "Future", created: Wire.now + 900)
    rejects { _ = try s.importReply(.init(workspace: workspace, items: [future])) }
    #expect(try s.read().requests.isEmpty)
}
@Test func unknownAndMissingCounts() throws {
    let partial = Data(#"{"result":"Passed","passedTests":1}"#.utf8)
    rejects { _ = try Wire.decode(TestSummary.self, partial) }
    let unknown = Data(
        #"{"result":"Unknown","passedTests":1,"failedTests":0,"skippedTests":0,"totalTestCount":1,"startTime":900,"finishTime":990}"#
            .utf8)
    let parsed = try Wire.decode(TestSummary.self, unknown).proof(ref, target: .simulator)
    #expect(parsed.result == .inconclusive)
    let s = try fresh()
    try s.record(.evidence(parsed))
    let k = try #require(s.read().cards["atlas"]?.key)
    rejects { try s.record(.grant(k, .review, seconds: 20)) }
    try s.record(.grant(k, .retest, seconds: 20))
}
@Test func corruptImageAndTimeReversal() throws {
    let s = try fresh(proof: true)
    let bad = Proof(ref, .device, .passed, 1, 0, started: 991, ended: 1000, before: Data([1]), after: Data([1]))
    rejects { try s.record(.evidence(bad)) }
    rejects { try s.record(.evidence(Proof(ref, .mac, .passed, 2, 0, started: 20, ended: 30))) }
}
@Test func differentVersionsAndHashes() throws {
    let s = try fresh(proof: true)
    let k = try #require(s.read().cards["atlas"]?.key)
    try s.record(.grant(k, .mockUpload, seconds: 60), id: "token", at: 1002)
    let next = Revision("atlas", "1.1", ref.sha)
    try s.record(.plan(next, title: "Atlas", goal: "Verify"), at: 1003)
    rejects { try s.record(.consume("token", k, .mockUpload), at: 1004) }
    #expect(try s.read().cards["atlas"]?.key == nil)
    try s.record(
        .plan(Revision("atlas", "1.0", String(repeating: "c", count: 40)), title: "Atlas", goal: "Verify"),
        at: 1004)
    rejects { try s.record(.consume("token", k, .mockUpload), at: 1005) }
}
