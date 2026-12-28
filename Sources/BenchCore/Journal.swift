import Darwin
import Foundation
import SQLite3

// Each operation owns its connection. BEGIN IMMEDIATE serializes validation and append
// across processes, including multiple instances of the Mac app.
private final class Connection {
    private var db: OpaquePointer?
    private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    init(_ url: URL) throws {
        guard let path = realpath(url.deletingLastPathComponent().path, nil) else {
            throw Refusal("Caminho inválido.")
        }
        defer { free(path) }
        let absolute = String(cString: path) + "/" + url.lastPathComponent
        try require(
            sqlite3_open_v2(
                absolute, &db,
                SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOFOLLOW | SQLITE_OPEN_FULLMUTEX, nil)
                == SQLITE_OK, "Base indisponível.")
        sqlite3_busy_timeout(db, 5000)
        try execute("PRAGMA synchronous=FULL")
        try execute("PRAGMA fullfsync=ON")
        try execute(
            "CREATE TABLE IF NOT EXISTS events(n INTEGER PRIMARY KEY, k TEXT UNIQUE, payload BLOB NOT NULL, digest TEXT NOT NULL)"
        )
        try execute(
            "CREATE TABLE IF NOT EXISTS checkpoint(slot INTEGER PRIMARY KEY, n INTEGER, payload BLOB, digest TEXT)"
        )
        for op in ["DELETE", "UPDATE"] {
            try execute(
                "CREATE TRIGGER IF NOT EXISTS deny\(op) BEFORE \(op) ON events BEGIN SELECT RAISE(ABORT,'append only'); END"
            )
        }
    }
    deinit { sqlite3_close(db) }
    func execute(_ sql: String, _ args: [Data] = [], row: ((OpaquePointer) throws -> Void)? = nil) throws {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let s = stmt else {
            throw Refusal("Falha ao preparar consulta.")
        }
        defer { sqlite3_finalize(s) }
        for (index, arg) in args.enumerated() {
            let rc = arg.withUnsafeBytes {
                sqlite3_bind_blob(s, Int32(index + 1), $0.baseAddress, Int32(arg.count), transient)
            }
            try require(rc == SQLITE_OK, "Falha ao vincular dados.")
        }
        while true {
            switch sqlite3_step(s) {
            case SQLITE_DONE: return
            case SQLITE_ROW: try row?(s)
            default: throw Refusal("Diário ocupado, corrompido ou sem espaço.")
            }
        }
    }
    func transaction<T>(write: Bool, _ body: () throws -> T) throws -> T {
        try execute(write ? "BEGIN IMMEDIATE" : "BEGIN")
        do {
            let result = try body()
            try execute("COMMIT")
            return result
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }
    func blob(_ s: OpaquePointer, _ column: Int32) throws -> Data {
        guard let ptr = sqlite3_column_blob(s, column) else { throw Refusal("Registro vazio.") }
        return Data(bytes: ptr, count: Int(sqlite3_column_bytes(s, column)))
    }
    func read(_ full: Bool = false) throws -> Board {
        var state = Board()
        if !full {
            try execute("SELECT n,payload,digest FROM checkpoint WHERE slot=1") { s in
                let bytes = try self.blob(s, 1)
                if try Data(Wire.digest(bytes).utf8) == self.blob(s, 2),
                    let saved = try? Wire.decode(Board.self, bytes), saved.revision == sqlite3_column_int64(s, 0)
                {
                    state = saved
                }
            }
        }
        try execute("SELECT n,payload,digest,k FROM events WHERE n > \(state.revision) ORDER BY n") { s in
            let bytes = try self.blob(s, 1)
            let key = try self.blob(s, 3)
            let digest = try self.blob(s, 2)
            let event = try Wire.decode(Entry.self, bytes)
            try require(
                sqlite3_column_int64(s, 0) == state.revision + 1 && Data(Wire.digest(bytes).utf8) == digest
                    && Data(event.id.utf8) == key, "Integridade do diário comprometida.")
            try state.apply(event)
        }
        try execute("SELECT COALESCE(MAX(n),0) FROM events") { s in
            try require(sqlite3_column_int64(s, 0) == state.revision, "Checkpoint fora de sequência.")
        }
        return state
    }
    func append(_ entry: Entry, to state: inout Board) throws -> Bool {
        var existing: Entry?
        let key = Data(entry.id.utf8)
        try execute("SELECT payload FROM events WHERE k=?", [key]) { s in
            existing = try Wire.decode(Entry.self, self.blob(s, 0))
        }
        if let existing {
            try require(existing.change == entry.change, "ID já usado com outros dados.")
            return false
        }
        try state.apply(entry)
        let data = try Wire.encode(entry)
        try execute(
            "INSERT INTO events VALUES(\(state.revision),?,?,?)", [key, data, Data(Wire.digest(data).utf8)])
        if state.revision.isMultiple(of: 8) {
            let snapshot = try Wire.encode(state)
            try require(snapshot.count <= 8_388_608, "Checkpoint excede 8 MiB.")
            try execute(
                "INSERT OR REPLACE INTO checkpoint VALUES(1,\(state.revision),?,?)",
                [snapshot, Data(Wire.digest(snapshot).utf8)])
        }
        return true
    }
}

public struct Journal: Sendable {
    public let folder: URL
    public static var demoFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BenchKit/Demo", isDirectory: true)
    }
    public init(_ folder: URL) throws {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let info = try FileManager.default.attributesOfItem(atPath: folder.path)
        try require(
            info[.type] as? FileAttributeType == .typeDirectory
                && (info[.ownerAccountID] as? NSNumber)?.uint32Value == geteuid()
                && ((info[.posixPermissions] as? NSNumber)?.intValue ?? 511) & 0o077 == 0,
            "Escolha uma pasta própria e privada (0700).")
        self.folder = folder.resolvingSymlinksInPath()
    }
    private func open() throws -> Connection {
        try Connection(folder.appendingPathComponent("board.sqlite"))
    }
    public func read(audit: Bool = false) throws -> Board {
        let db = try open()
        return try db.transaction(write: false) {
            let state = try db.read()
            if audit {
                let replay = try db.read(true)
                try require(replay == state, "Divergência no replay.")
            }
            return state
        }
    }
    @discardableResult public func record(
        _ change: Change, id: String = UUID().uuidString,
        at: Int64? = nil
    ) throws -> Bool {
        try batch([(id, change)], at: at) == 1
    }
    @discardableResult public func batch(
        _ changes: [(String, Change)], at: Int64? = nil,
        onlyIfEmpty: Bool = false
    ) throws -> Int {
        let db = try open()
        return try db.transaction(write: true) {
            var state = try db.read()
            if onlyIfEmpty && state.revision > 0 { return 0 }
            let time = at ?? Wire.now
            var count = 0
            for (id, change) in changes {
                if try db.append(.init(id: id, at: time, change: change), to: &state) { count += 1 }
            }
            if changes.contains(where: { if case .evidence = $0.1 { true } else { false } }) {
                try require(
                    try Wire.encode(state).count <= 7_340_032, "Pouco espaço no quadro. Use imagens menores.")
            }
            return count
        }
    }
    public func importReply(_ packet: Reply) throws -> Int {
        let workspace = try read().workspace
        try require(
            packet.workspace == workspace && packet.schema == 1 && (1...100).contains(packet.items.count),
            "Resposta inválida.")
        return try batch(packet.items.map { ("reply-" + $0.id.uuidString, .request($0)) })
    }
}
