import Foundation
import ImageIO
import UniformTypeIdentifiers

func validateImage(_ data: Data) throws {
    guard data.count <= 512 * 1024, let source = CGImageSourceCreateWithData(data as CFData, nil),
        CGImageSourceGetType(source) as String? == UTType.png.identifier, CGImageSourceGetCount(source) == 1,
        let meta = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
        let w = meta[kCGImagePropertyPixelWidth] as? Int, let h = meta[kCGImagePropertyPixelHeight] as? Int,
        (1...3000).contains(w), (1...3000).contains(h), w * h <= 5_000_000,
        CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
    else {
        throw Refusal("PNG inválido ou grande demais (512 KiB, 5 MP).")
    }
}

// This packet is private. It carries the acceptance criteria and optional screenshots.
// Only the numeric summary in the CLI is intended to be shared outside the review pair.
public struct Packet: Codable, Sendable, Equatable {
    public let schema: Int
    public let workspace: String
    public let revision, updated, exported: Int64
    public internal(set) var cards: [Card]
    public let delivery: Delivery?
    public let decisions: [Decision]?
    public let acknowledged: [UUID]
    public let resources: [Resource]
    public init(_ board: Board, now: Int64 = Wire.now) {
        self.init(board, now: now, after: 0)
    }
    init(_ board: Board, now: Int64, after: Int64) {
        schema = 1
        workspace = board.workspace
        revision = board.revision
        updated = board.updated
        exported = now
        cards = board.ordered.filter { $0.sequence > after }
        delivery = board.delivery
        decisions = board.grants.values.sorted { $0.id < $1.id }.map(Decision.init)
        acknowledged = board.requests.map(\.id)
        resources = board.active(now).map(\.resource)
    }
    public func validate(now: Int64 = Wire.now) throws {
        try validateContents(now: now)
        if let key = delivery?.current?.key {
            try require(
                cards.contains { $0.key == key && $0.proof?.target == .fixture && $0.canReview },
                "A distribuição não corresponde à revisão.")
        }
    }
    func validateContents(now: Int64) throws {
        try delivery?.validate(revision: revision, at: updated)
        try require(
            schema == 1 && revision > 0 && workspace.count == 64 && updated > 0 && updated <= exported
                && exported <= now && cards.count <= 50 && Set(cards.map(\.id)).count == cards.count,
            "Quadro inválido.")
        for card in cards {
            try card.revision.validate()
            try require(
                card.sequence > 0 && card.sequence <= revision && safeText(card.title, max: 140)
                    && safeText(card.goal), "Frente inválida.")
            if let proof = card.proof {
                try proof.validate(updated)
                try require(proof.revision == card.revision, "Divergência no pacote.")
            }
        }
    }
}
public struct Reply: Codable, Sendable, Equatable {
    public let schema: Int
    public let workspace: String
    public let items: [Request]
    public init(workspace: String, items: [Request]) {
        self.schema = 1
        self.workspace = workspace
        self.items = items
    }
}
public struct Companion: Codable, Sendable, Equatable {
    public private(set) var snapshot: Packet?
    public private(set) var pending = [Request]()
    public init() {}
    public mutating func accept(_ packet: Packet, now: Int64 = Wire.now) throws {
        try packet.validate(now: now)
        if let previous = snapshot, previous.workspace == packet.workspace {
            try require(
                previous.revision <= packet.revision && previous.exported <= packet.exported, "Cópia mais antiga.")
        } else {
            try require(pending.isEmpty, "Há pedidos locais para outro quadro.")
        }
        snapshot = packet
        pending.removeAll { packet.acknowledged.contains($0.id) }
    }
    public mutating func enqueue(_ key: BindingKey, action: Action, note: String, now: Int64 = Wire.now) throws {
        guard let packet = snapshot, let card = packet.cards.first(where: { $0.key == key }) else {
            throw Refusal("Atualize a cópia.")
        }
        try require(
            now >= packet.exported && now - packet.exported < 900,
            "Cópia antiga. Importe uma nova antes de decidir.")
        try require(
            pending.count < 100 && safeText(note) && (action == .retest || (action == .review && card.canReview)),
            "Informe um parecer válido. Ação indisponível.")
        pending.append(.init(key: key, action: action, note: note, created: now))
    }
    public mutating func discard(_ id: UUID) { pending.removeAll { $0.id == id } }
    public var reply: Reply { Reply(workspace: snapshot?.workspace ?? "", items: pending) }
}
