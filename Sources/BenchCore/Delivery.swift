import Foundation

/// Signed and received artifacts aren't installable. This fixture requires a separate
/// distribution observation for the same artifact, audience and build.
public enum DeliveryStage: String, Codable, CaseIterable, Sendable {
    case pending, signed, sent, processing, available
    public var label: String {
        switch self {
        case .pending: "Pendente"
        case .signed: "Assinada"
        case .sent: "Enviada"
        case .processing: "Processando"
        case .available: "Disponível"
        }
    }
    public var source: String {
        switch self {
        case .pending: "Revisão"
        case .signed: "Arquivo local"
        case .sent: "Recibo de envio"
        case .processing: "Processamento"
        case .available: "Distribuição interna"
        }
    }
    var signal: String {
        switch self {
        case .pending: ""
        case .signed: "SIGNED"
        case .sent: "RECEIVED"
        case .processing: "PROCESSING"
        case .available: "VALID/INTERNAL_ONLY/IN_BETA_TESTING"
        }
    }
    var next: DeliveryStage? {
        switch self {
        case .pending: .signed
        case .signed: .sent
        case .sent: .processing
        case .processing: .available
        case .available: nil
        }
    }
}

public struct DeliveryReceipt: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let key: BindingKey
    public let stage: DeliveryStage
    public let source, signal: String
    public let observed: Int64
    // An internal deep link. The viewer resolves it only in this build's receipt list.
    public let reference: String

    func validate(for key: BindingKey, after previous: DeliveryReceipt?, since: Int64, now: Int64) throws {
        try require(
            self.key == key && slug(id) && reference == "bench://receipt/" + id,
            "Recibo de outra revisão ou referência inválida.")
        try require(
            (previous?.stage ?? .pending).next == stage && source == stage.source && signal == stage.signal,
            "Etapa, origem ou sinal incompatível.")
        try require(
            observed >= (previous?.observed ?? since) && observed <= now, "Recibo fora de ordem ou futuro.")
    }
}

public struct Candidate: Codable, Equatable, Sendable, Identifiable {
    public var id: Int64 { key.sequence }
    public let key: BindingKey
    public let created: Int64
    public internal(set) var replaced: Int64?
    public internal(set) var receipts: [DeliveryReceipt] = []
    public internal(set) var feedback: [Request] = []
    public var stage: DeliveryStage { receipts.last?.stage ?? .pending }
    public var name: String { key.revision.version }
    public func isAvailable(at now: Int64) -> Bool {
        guard replaced == nil, stage == .available, let time = receipts.last?.observed else { return false }
        return now >= time && now - time < 900
    }
    public func answer(at now: Int64) -> String {
        if replaced != nil { return "Substituída · não instalar" }
        switch stage {
        case .pending: return "Ainda não · revisão pendente"
        case .signed: return "Ainda não · falta o envio"
        case .sent: return "Ainda não · envio recebido"
        case .processing: return "Ainda não · em processamento"
        case .available:
            return isAvailable(at: now) ? "Sim, para testadores internos" : "Confirme a disponibilidade de novo"
        }
    }
    public func receipt(at link: String) -> DeliveryReceipt? { receipts.first { $0.reference == link } }

    func acceptsHistory(_ request: Request) -> Bool {
        guard let replaced else { return false }
        return request.action == .review && request.key == key && request.created >= created
            && request.created <= replaced
    }
}

/// This optional projection covers one explicitly tracked demo stream per board.
/// A copied decision can never invoke a command or grant authority.
public struct Delivery: Codable, Sendable, Equatable {
    public internal(set) var builds: [Candidate] = []
    public var current: Candidate? { builds.last.flatMap { $0.replaced == nil ? $0 : nil } }
    public var history: [Candidate] { builds.filter { $0.replaced != nil } }

    mutating func retire(_ stream: String, at now: Int64) {
        guard current?.key.revision.stream == stream else { return }
        builds[builds.count - 1].replaced = now
    }
    mutating func start(_ key: BindingKey, at now: Int64) throws {
        try require(
            current == nil && builds.count < 50
                && builds.allSatisfy { $0.key.revision.stream == key.revision.stream && $0.id < key.sequence },
            "Já existe outra revisão em acompanhamento.")
        builds.append(Candidate(key: key, created: now))
    }
    mutating func add(_ receipt: DeliveryReceipt, at now: Int64) throws {
        guard let build = current else { throw Refusal("Não há candidata ativa.") }
        try require(!builds.contains { $0.receipt(at: receipt.reference) != nil }, "Referência em uso.")
        try receipt.validate(for: build.key, after: build.receipts.last, since: build.created, now: now)
        builds[builds.count - 1].receipts.append(receipt)
    }
    mutating func annotate(_ request: Request) {
        if request.action == .review, let index = builds.firstIndex(where: { $0.key == request.key }) {
            builds[index].feedback.append(request)
        }
    }
    func validate(revision: Int64, at now: Int64) throws {
        try require(!builds.isEmpty && builds.count <= 50, "Histórico inválido.")
        var lastSequence: Int64 = 0
        var lastEnd: Int64 = 0
        var references = Set<String>()
        var notes = Set<UUID>()
        for build in builds {
            try build.key.revision.validate()
            let end = build.replaced ?? now
            try require(
                build.id > lastSequence && build.id <= revision && build.created > 0 && build.created >= lastEnd
                    && end >= build.created && end <= now
                    && build.key.revision.stream == builds.first?.key.revision.stream
                    && build.key.artifact.wholeMatch(of: /[0-9a-f]{64}/) != nil
                    && (build.replaced != nil || build.id == builds.last?.id), "Histórico incoerente.")
            var previous: DeliveryReceipt?
            for item in build.receipts {
                try require(references.insert(item.id).inserted, "Referência repetida.")
                try item.validate(for: build.key, after: previous, since: build.created, now: end)
                previous = item
            }
            for note in build.feedback {
                try require(
                    note.key == build.key && note.action == .review && safeText(note.note)
                        && note.created >= build.created && note.created <= end && notes.insert(note.id).inserted,
                    "Parecer incompatível com o histórico.")
            }
            lastSequence = build.id
            lastEnd = end
        }
    }
}
