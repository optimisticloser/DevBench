import Foundation

/// One replayable, offline scenario shared by the CLI, native views and tests.
public enum DeliveryDemo {
    public static func entries(until stage: DeliveryStage = .available, start: Int64) throws -> [Entry] {
        var entries: [Entry] = []
        var state = Board()
        func apply(_ id: String, _ offset: Int64, _ change: Change) throws {
            let event = Entry(id: id, at: start + offset, change: change)
            try state.apply(event)
            entries.append(event)
        }
        func track(_ name: String, _ offset: Int64) throws -> BindingKey {
            let revision = Revision("atlas", name, String(repeating: name.lowercased(), count: 40))
            try apply(
                "plan-" + name, offset,
                .plan(
                    revision, title: "Atlas · revisão " + name,
                    goal: "Conferir o marcador final do percurso."))
            try apply(
                "proof-" + name, offset,
                .evidence(
                    Proof(
                        revision, .fixture, .passed, 1, 0,
                        started: start + offset - 9, ended: start + offset,
                        packageSHA256: Wire.digest(Data(("fixture-" + name).utf8)))))
            guard let key = state.cards["atlas"]?.key else { throw Refusal("Exemplo incompleto.") }
            try apply("watch-" + name, offset, .watch(key))
            return key
        }
        let a = try track("A", 0)
        guard stage != .pending else { return entries }
        let visual = Request(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000041")!, key: a,
            action: .review, note: "O marcador está alinhado na revisão A.", created: start + 25)
        let b = try track("B", 60)
        try apply("reply-" + visual.id.uuidString, 75, .request(visual))
        for (index, step) in DeliveryStage.allCases.dropFirst().enumerated() {
            let offset = Int64(90 + 60 * index)
            let id = "atlas-b-" + step.rawValue
            let receipt = DeliveryReceipt(
                id: id, key: b, stage: step, source: step.source, signal: step.signal,
                observed: start + offset, reference: "bench://receipt/" + id)
            try apply(id, offset, .deliveryReceipt(receipt))
            if step == stage { break }
        }
        return entries
    }
    public static func sample(until stage: DeliveryStage = .available, now: Int64 = Wire.now) throws -> Board {
        var board = Board()
        for event in try entries(until: stage, start: now - 300) { try board.apply(event) }
        return board
    }
    public static func seed(_ journal: Journal, until stage: DeliveryStage, now: Int64 = Wire.now) throws {
        let state = try journal.read(audit: true)
        let start = state.delivery?.builds.first?.created ?? now - 300
        let events = try entries(until: stage, start: start)
        // Never rewind an existing journal or add the scenario to an unrelated board.
        var prior = Board()
        for event in events.prefix(Int(state.revision)) { try prior.apply(event) }
        try require(prior == state, "Use um diário de exemplo vazio ou avance a etapa atual.")
        for event in events.dropFirst(Int(state.revision)) {
            try journal.record(event.change, id: event.id, at: event.at)
        }
    }
}
