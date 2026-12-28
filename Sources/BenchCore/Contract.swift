import CryptoKit
import Foundation

public struct Refusal: Error, LocalizedError, CustomStringConvertible, Sendable {
    public let description: String
    public var errorDescription: String? { description }
    public init(_ message: String) { description = message }
}

func require(_ valid: Bool, _ reason: String) throws {
    if !valid { throw Refusal(reason) }
}
func slug(_ text: String) -> Bool {
    text.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9_.-]{0,79}/) != nil
}
func safeText(_ text: String, max: Int = 500) -> Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.utf8.count <= max
        && !text.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
}
public enum Wire {
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(value)
    }
    public static func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        try require(data.count <= 8_388_608, "Arquivo excede 8 MiB.")
        return try JSONDecoder().decode(type, from: data)
    }
    public static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    public static var now: Int64 { Int64(Date().timeIntervalSince1970) }
}

public enum Target: String, Codable, Sendable, CaseIterable { case mac, simulator, device, catalog, fixture }
public enum Outcome: String, Codable, Sendable { case passed, failed, inconclusive }
public enum Action: String, Codable, Sendable { case review, retest, mockUpload }
public enum Resource: String, Codable, Sendable, CaseIterable { case xcode, simulator, instruments }
public struct Revision: Codable, Sendable, Equatable {
    public let stream, version, sha: String
    public init(_ stream: String, _ version: String, _ sha: String) {
        self.stream = stream
        self.version = version
        self.sha = sha
    }
    func validate() throws {
        try require(
            slug(stream) && slug(version) && sha.wholeMatch(of: /[0-9a-f]{40}([0-9a-f]{24})?/) != nil,
            "Use frente, versão e SHA completo em minúsculas.")
    }
}
public struct Proof: Codable, Sendable, Equatable {
    public let revision: Revision
    public let target: Target
    public let result: Outcome
    public let passed, failed, skipped: Int
    public let started, ended: Int64
    public let beforePNG, afterPNG: Data?
    public let packageSHA256: String?
    public init(
        _ revision: Revision, _ target: Target, _ result: Outcome, _ passed: Int, _ failed: Int,
        skipped: Int = 0, started: Int64, ended: Int64, before: Data? = nil, after: Data? = nil,
        packageSHA256: String? = nil
    ) {
        self.revision = revision
        self.target = target
        self.result = result
        self.passed = passed
        self.failed = failed
        self.skipped = skipped
        self.started = started
        self.ended = ended
        self.beforePNG = before
        self.afterPNG = after
        self.packageSHA256 = packageSHA256
    }
    func validate(_ now: Int64) throws {
        try revision.validate()
        if let hash = packageSHA256 {
            try require(hash.wholeMatch(of: /[0-9a-f]{64}/) != nil, "Digest de pacote inválido.")
        }
        try require(started > 0 && started <= ended && ended <= now, "Intervalo inválido ou futuro.")
        try require([passed, failed, skipped].allSatisfy { (0...1_000_000).contains($0) }, "Contagem inválida.")
        if result == .passed {
            try require(passed > 0 && failed == 0 && skipped == 0, "Sucesso sem prova completa.")
        }
        if result == .failed { try require(failed > 0, "Falha sem contagem.") }
        try require((beforePNG == nil) == (afterPNG == nil), "Par de imagens incompleto.")
        for png in [beforePNG, afterPNG].compactMap({ $0 }) {
            try validateImage(png)
        }
    }
}
public struct BindingKey: Codable, Sendable, Equatable {
    public let revision: Revision
    public let artifact: String
    public let sequence: Int64
}
public struct Card: Codable, Identifiable, Sendable, Equatable {
    public var id: String { revision.stream }
    public internal(set) var revision: Revision
    public internal(set) var title, goal: String
    public internal(set) var proof: Proof?
    public internal(set) var sequence: Int64
    public var key: BindingKey? {
        guard let proof, let bytes = try? Wire.encode(proof) else { return nil }
        return .init(revision: revision, artifact: Wire.digest(bytes), sequence: sequence)
    }
    public var canReview: Bool { proof?.result == .passed }
}
public struct Lease: Codable, Sendable, Equatable, Identifiable {
    public var id: String { resource.rawValue }
    public let resource: Resource
    public let stream, holder, token: String
    public let start, until: Int64
}
public struct Request: Codable, Sendable, Identifiable, Equatable {
    public let id: UUID
    public let key: BindingKey
    public let action: Action
    public let note: String
    public let created: Int64
    public init(id: UUID = UUID(), key: BindingKey, action: Action, note: String, created: Int64 = Wire.now) {
        self.id = id
        self.key = key
        self.action = action
        self.note = note
        self.created = created
    }
}
public struct Grant: Codable, Sendable, Equatable, Identifiable {
    public enum Status: String, Codable, Sendable { case open, revoked, spent }
    public let id: String
    public let key: BindingKey
    public let action: Action
    public let expires: Int64
    public internal(set) var status: Status
}
public enum Change: Codable, Equatable, Sendable {
    case plan(Revision, title: String, goal: String)
    case evidence(Proof)
    case claim(Resource, stream: String, holder: String, seconds: Int)
    case release(Resource, token: String)
    case watch(BindingKey)
    case deliveryReceipt(DeliveryReceipt)
    case request(Request)
    case grant(BindingKey, Action, seconds: Int)
    case revoke(String)
    case consume(String, BindingKey, Action)
}
public struct Entry: Codable, Sendable, Equatable {
    public let id: String
    public let at: Int64
    public let change: Change
}
public struct Activity: Codable, Sendable, Equatable, Identifiable {
    public let id, stream, label: String
    public let at: Int64
}
public struct Board: Codable, Sendable, Equatable {
    public internal(set) var workspace = ""
    public internal(set) var revision: Int64 = 0
    public internal(set) var updated: Int64 = 0
    public internal(set) var cards = [String: Card]()
    public internal(set) var leases = [Resource: Lease]()
    public internal(set) var delivery: Delivery?
    public internal(set) var requests = [Request]()
    public internal(set) var grants = [String: Grant]()
    public internal(set) var recent = [Activity]()
    public init() {}
    public var ordered: [Card] { cards.values.sorted { $0.id < $1.id } }
    public func active(_ now: Int64 = Wire.now) -> [Lease] {
        leases.values.filter { $0.until > now }.sorted { $0.id < $1.id }
    }
    public func status(_ grant: Grant, now: Int64 = Wire.now) -> String {
        if grant.status == .revoked { return "Revogada" }
        if grant.status == .spent { return "Usada" }
        if cards[grant.key.revision.stream]?.key != grant.key { return "Substituída" }
        return now < grant.expires ? "Vigente" : "Expirada"
    }
    func check(_ key: BindingKey, _ action: Action) throws {
        guard let card = cards[key.revision.stream], card.key == key else {
            throw Refusal("Revisão, artefato ou geração divergente.")
        }
        try require(action == .retest || card.canReview, "Falta prova de sucesso.")
    }
    mutating func apply(_ event: Entry) throws {
        let now = event.at
        try require(slug(event.id) && now >= updated && now > 0, "ID ou relógio inválido.")
        let stream: String
        let label: String
        switch event.change {
        case .plan(let ref, let title, let goal):
            try ref.validate()
            try require(safeText(title, max: 140) && safeText(goal), "Título ou objetivo inválido.")
            stream = ref.stream
            try require(cards[stream] != nil || cards.count < 50, "Limite local de frentes.")
            delivery?.retire(stream, at: now)
            cards[stream] = .init(revision: ref, title: title, goal: goal, sequence: revision + 1)
            label = "Critério definido"
        case .evidence(let proof):
            try proof.validate(now)
            stream = proof.revision.stream
            try require(cards[stream]?.revision == proof.revision, "Evidência de outra revisão.")
            try require(cards[stream]?.proof?.ended ?? 0 <= proof.ended, "Recibo anterior ao atual.")
            delivery?.retire(stream, at: now)
            cards[stream]?.proof = proof
            cards[stream]?.sequence = revision + 1
            label = proof.result == .passed ? "Recibo recebido" : "Recibo requer atenção"
        case .claim(let resource, let name, let holder, let seconds):
            stream = name
            try require(cards[stream] != nil && slug(holder) && (1...3600).contains(seconds), "Reserva inválida.")
            let busy = active(now)
            if let owner = busy.first(where: { $0.resource == resource }) {
                throw Refusal("Ocupado por \(owner.holder) até \(owner.until).")
            }
            try require(busy.count < 2, "Limite de duas reservas.")
            leases[resource] = .init(
                resource: resource, stream: stream, holder: holder, token: event.id,
                start: now, until: now + Int64(seconds))
            label = "Reserva de \(resource.rawValue)"
        case .release(let resource, let token):
            guard let lease = leases[resource], lease.token == token, lease.until > now else {
                throw Refusal("Reserva expirada ou substituída.")
            }
            stream = lease.stream
            leases[resource] = nil
            label = "Recurso liberado"
        case .watch(let key):
            stream = key.revision.stream
            try check(key, .review)
            try require(
                cards[stream]?.proof?.target == .fixture, "Este acompanhamento aceita somente demonstrações.")
            var timeline = delivery ?? Delivery()
            try timeline.start(key, at: now)
            delivery = timeline
            label = "Revisão pendente"
        case .deliveryReceipt(let receipt):
            stream = receipt.key.revision.stream
            try check(receipt.key, .review)
            try require(delivery != nil && event.id == receipt.id, "Referência inválida.")
            try delivery?.add(receipt, at: now)
            label = receipt.stage.label
        case .request(let request):
            try require(
                request.action != .mockUpload && safeText(request.note) && request.created > 0
                    && request.created <= now && now - request.created <= 86400,
                "Pedido fora do prazo ou inválido.")
            let archived = delivery?.history.contains { $0.acceptsHistory(request) } == true
            if !archived { try check(request.key, request.action) }
            if delivery?.current?.key == request.key, let watched = delivery?.current {
                try require(request.created >= watched.created, "Parecer anterior à revisão.")
            }
            try require(!requests.contains { $0.id == request.id }, "Pedido repetido.")
            stream = request.key.revision.stream
            requests.append(request)
            delivery?.annotate(request)
            label = archived ? "Parecer arquivado sem autorização" : "Parecer recebido"
        case .grant(let key, let action, let seconds):
            try check(key, action)
            try require((1...900).contains(seconds), "Prazo máximo de 15 minutos.")
            stream = key.revision.stream
            grants[event.id] = .init(
                id: event.id, key: key, action: action, expires: now + Int64(seconds), status: .open)
            label = "Autorização local"
        case .revoke(let id):
            guard let grant = grants[id], grant.status == .open else { throw Refusal("Autorização indisponível.") }
            stream = grant.key.revision.stream
            grants[id]?.status = .revoked
            label = "Autorização revogada"
        case .consume(let id, let key, let action):
            try check(key, action)
            guard let grant = grants[id], grant.key == key, grant.action == action,
                grant.status == .open, now < grant.expires
            else { throw Refusal("Ação recusada.") }
            stream = key.revision.stream
            grants[id]?.status = .spent
            label = "Simulação local concluída"
        }
        if revision == 0 { workspace = Wire.digest(try Wire.encode(event)) }
        revision += 1
        updated = now
        recent = Array(([Activity(id: event.id, stream: stream, label: label, at: now)] + recent).prefix(24))
    }
}
