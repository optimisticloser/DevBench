import BenchCore
import Darwin
import Foundation

let help = """
    devbench [--home PRIVATE_DIRECTORY] COMMAND [arguments]
    Without --home, use the Mac app's Demo. An explicit home starts empty.
      demo | status | audit | report | preflight | git-head
      demo-ab [pending|signed|sent|processing|available]   isolated fixture
      availability | receipt REFERENCE                   read local records
      plan ID STREAM VERSION FULL_SHA TITLE GOAL
      proof ID FILE                         import a Proof JSON from the working directory
      summary ID STREAM VERSION SHA TARGET FILE  import xcresulttool summary JSON
      claim ID STREAM RESOURCE HOLDER SECONDS   (preflight required first)
      release ID RESOURCE CLAIM_ID
      grant ID STREAM ACTION DIGEST SEQUENCE SECONDS
      revoke ID GRANT_ID
      consume ID GRANT_ID STREAM ACTION DIGEST SEQUENCE   (simulation only)
      packet NEW_FILE | receive REPLY_FILE | ota-check STREAM PLAN_FILE PACKAGE_FILE
    Resources: xcode, simulator, instruments. Actions: review, retest, mockUpload.
    Local JSON. No shell, publishing, uploads, or remote execution.
    """
func output<T: Encodable>(_ value: T) throws {
    FileHandle.standardOutput.write(try Wire.encode(value))
    print("")
}
func run(_ path: String, _ args: [String]) throws -> (Int32, String) {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: path)
    task.arguments = args
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    try task.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    return (
        task.terminationStatus,
        String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    )
}
func free(_ url: URL) throws -> Int64 {
    guard
        let value = try FileManager.default.attributesOfFileSystem(forPath: url.path)[.systemFreeSize] as? NSNumber
    else { throw Refusal("Espaço desconhecido.") }
    return value.int64Value
}
func check(_ journal: Journal) throws -> Preflight {
    let result = try run("/usr/bin/pgrep", ["-x", "xcodebuild"])
    guard [0, 1].contains(result.0) else { throw Refusal("Processos desconhecidos.") }
    return try Preflight(
        dataBytes: free(URL(fileURLWithPath: "/System/Volumes/Data")),
        artifactBytes: free(journal.folder), busy: result.0 == 0)
}
func main() throws {
    umask(0o077)
    var args = Array(CommandLine.arguments.dropFirst())
    let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let explicit = args.first == "--home"
    if explicit && args.count < 3 { throw Refusal(help) }
    let root = explicit ? URL(fileURLWithPath: args[1], relativeTo: cwd).standardizedFileURL : Journal.demoFolder
    if explicit { args.removeFirst(2) }
    guard let command = args.first, !["help", "--help", "-h"].contains(command) else {
        print(help)
        return
    }
    args.removeFirst()
    func arity(_ n: Int) throws { if args.count != n { throw Refusal(help) } }
    func argument<T>(_ value: T?) throws -> T {
        guard let value else { throw Refusal("Argumento inválido.") }
        return value
    }
    func load<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        try Wire.decode(type, Files.read(cwd, name: name))
    }
    if command == "git-head" {
        try arity(0)
        let r = try run("/usr/bin/git", ["rev-parse", "--verify", "HEAD^{commit}"])
        guard r.0 == 0 && [40, 64].contains(r.1.count) else { throw Refusal("Commit ausente.") }
        try output(["commit": r.1])
        return
    }
    let fixture = command == "demo-ab" || command == "availability" || command == "receipt"
    let selected =
        fixture && !explicit
        ? Journal.demoFolder.deletingLastPathComponent().appendingPathComponent("DemoAB") : root
    let store = try Journal(selected)
    if (!explicit && !fixture) || command == "demo" { try Demo.seed(store) }
    func append(_ change: Change) throws {
        let inserted = try store.record(change, id: args[0])
        try output(["recorded": inserted])
    }
    func binding(_ i: Int) throws -> BindingKey {
        let key = try argument(store.read().cards[args[i]]?.key)
        guard args[i + 2] == key.artifact && args[i + 3] == String(key.sequence) else {
            throw Refusal("Referência desatualizada.")
        }
        return key
    }
    switch command {
    case "demo-ab", "availability":
        if command == "demo-ab" {
            if args.count > 1 { throw Refusal(help) }
            try DeliveryDemo.seed(store, until: argument(DeliveryStage(rawValue: args.first ?? "available")))
        } else {
            try arity(0)
        }
        let board = try store.read(audit: true)
        let timeline = try argument(board.delivery)
        struct Availability: Encodable {
            let simulation: Bool
            let answer: String
            let availableForInternalTesting: Bool
            let currentRevision: String?
            let stage: DeliveryStage?
            let delivery: Delivery
            let grants: Int
        }
        let now = Wire.now
        try output(
            Availability(
                simulation: true, answer: timeline.current?.answer(at: now) ?? "Sem candidata ativa",
                availableForInternalTesting: timeline.current?.isAvailable(at: now) ?? false,
                currentRevision: timeline.current?.name, stage: timeline.current?.stage, delivery: timeline,
                grants: board.grants.count))
    case "receipt":
        try arity(1)
        let delivery = try argument(store.read(audit: true).delivery)
        try output(argument(delivery.builds.compactMap { $0.receipt(at: args[0]) }.first))
    case "demo", "status", "audit":
        try arity(0)
        let b = try store.read(audit: command == "audit")
        struct Brief: Encodable {
            struct Work: Encodable {
                let title, goal: String
                let revision: Revision
                let key: BindingKey?
                let result: Outcome?
                let target: Target?
            }
            let revision, updated: Int64
            let delivery: Delivery?
            let work: [Work]
            let active: [Lease]
            let requests: [Request]
            let grants: [Grant]
        }
        try output(
            Brief(
                revision: b.revision, updated: b.updated, delivery: b.delivery,
                work: b.ordered.map {
                    .init(
                        title: $0.title, goal: $0.goal, revision: $0.revision, key: $0.key,
                        result: $0.proof?.result, target: $0.proof?.target)
                }, active: b.active(), requests: b.requests, grants: b.grants.values.sorted { $0.id < $1.id }))
    case "report":
        try arity(0)
        let b = try store.read(audit: true)
        try output([
            "schema": 1, "streams": b.cards.count, "receipts": b.ordered.compactMap(\.proof).count,
            "requests": b.requests.count, "events": Int(b.revision), "activeLeases": b.active().count,
        ])
    case "preflight":
        try arity(0)
        let p = try check(store)
        try output([
            "allowed": p.allowed, "xcodeBusy": p.busy, "dataSpaceOK": p.dataBytes >= 10_737_418_240,
            "artifactSpaceOK": p.artifactBytes >= 10_737_418_240,
        ])
        if !p.allowed { exit(75) }
    case "plan":
        try arity(6)
        try append(.plan(Revision(args[1], args[2], args[3]), title: args[4], goal: args[5]))
    case "proof":
        try arity(2)
        try append(.evidence(load(Proof.self, args[1])))
    case "summary":
        try arity(6)
        let ref = Revision(args[1], args[2], args[3])
        try append(
            .evidence(load(TestSummary.self, args[5]).proof(ref, target: argument(Target(rawValue: args[4])))))
    case "claim":
        try arity(5)
        guard try check(store).allowed else { throw Refusal("Preflight bloqueado.") }
        try append(
            .claim(
                argument(Resource(rawValue: args[2])), stream: args[1], holder: args[3],
                seconds: argument(Int(args[4]))))
    case "release":
        try arity(3)
        try append(.release(argument(Resource(rawValue: args[1])), token: args[2]))
    case "grant":
        try arity(6)
        try append(.grant(binding(1), argument(Action(rawValue: args[2])), seconds: argument(Int(args[5]))))
    case "consume":
        try arity(6)
        try append(.consume(args[1], binding(2), argument(Action(rawValue: args[3]))))
    case "revoke":
        try arity(2)
        try append(.revoke(args[1]))
    case "packet":
        try arity(1)
        let packet = Packet(try store.read(audit: true))
        try packet.validate()
        try Wire.encode(packet).write(
            to: URL(fileURLWithPath: args[0], relativeTo: cwd), options: .withoutOverwriting)
        try output(["written": true])
    case "receive":
        try arity(1)
        try output(["accepted": store.importReply(load(Reply.self, args[0]))])
    case "ota-check":
        try arity(3)
        let plan = try load(DeliveryPlan.self, args[1])
        try plan.check(
            against: argument(store.read().cards[args[0]]), packageDigest: Files.packageDigest(cwd, name: args[2]))
        try output([
            "declarationsConsistent": true, "signatureVerifiedHere": false, "served": false, "installed": false,
        ])
    default: throw Refusal(help)
    }
}
do { try main() } catch {
    let message = (error as? Refusal)?.description ?? "Falha ao ler ou gravar dados locais."
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}
