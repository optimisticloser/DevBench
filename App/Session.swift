import BenchCore
import SwiftUI
import UniformTypeIdentifiers

struct ExchangeFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw Refusal("Arquivo vazio.") }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

@Observable @MainActor final class Session {
    var board = Board()
    var phone = Companion()
    var isDemo = true
    var error: String?
    var notice: String?
    var importing = false
    var pickingFolder = false
    var document: ExchangeFile?
    var exporting = false
    var loaded = false
    var freeBytes: Int64?
    private var root = Journal.demoFolder
    private var lastModified: Date?
    private var phoneFile: URL {
        Journal.demoFolder.deletingLastPathComponent().appendingPathComponent("offline.private.json")
    }

    func start() {
        guard !loaded else { return }
        loaded = true
        #if os(macOS)
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "--home"), args.indices.contains(i + 1) {
                root = URL(fileURLWithPath: args[i + 1])
                isDemo = false
            }
            refresh()
        #else
            handle {
                if FileManager.default.fileExists(atPath: phoneFile.path) {
                    phone = try Wire.decode(Companion.self, Data(contentsOf: phoneFile))
                    try phone.snapshot?.validate()
                    isDemo = false
                } else {
                    try phone.accept(Packet(Demo.sample()))
                }
            }
        #endif
    }
    func handle(_ work: () throws -> Void) {
        do { try work() } catch let e as Refusal { error = e.description } catch {
            self.error = "Não foi possível ler ou gravar o arquivo."
        }
    }
    func refresh(ifChanged: Bool = false) {
        handle {
            let fm = FileManager.default
            let file = root.appendingPathComponent("board.sqlite")
            let change = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            if ifChanged, let change, change == lastModified { return }
            if !isDemo && !fm.fileExists(atPath: file.path) {
                throw Refusal("Diário indisponível. Confira o volume.")
            }
            let journal = try Journal(root)
            if isDemo { try Demo.seed(journal) }
            board = try journal.read()
            lastModified = change
            freeBytes =
                (try? fm.attributesOfFileSystem(forPath: root.path)[.systemFreeSize] as? NSNumber)?.int64Value
        }
    }
    func switchTo(_ folder: URL) {
        handle {
            guard FileManager.default.fileExists(atPath: folder.appendingPathComponent("board.sqlite").path)
            else { throw Refusal("Selecione a pasta que contém board.sqlite.") }
            let journal = try Journal(folder)
            board = try journal.read(audit: true)
            root = folder
            isDemo = folder.standardizedFileURL == Journal.demoFolder.standardizedFileURL
            refresh()
        }
    }
    func save(_ next: Companion) throws {
        if !isDemo {
            try FileManager.default.createDirectory(
                at: phoneFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Wire.encode(next).write(to: phoneFile, options: [.atomic, .completeFileProtection])
        }
        phone = next
    }
    func importFile(_ picked: Result<URL, Error>) {
        handle {
            let url = try picked.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true,
                let size = info.fileSize, (1...8_388_608).contains(size)
            else { throw Refusal("Arquivo inválido.") }
            // A document picker grants access to the file, not its parent folder.
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            let data = try file.read(upToCount: 8_388_609) ?? Data()
            guard data.count == size else { throw Refusal("Arquivo alterado durante leitura.") }
            #if os(macOS)
                let count = try Journal(root).importReply(Wire.decode(Reply.self, data))
                refresh()
                notice = "\(count) novos pareceres. Nenhuma ação foi executada."
            #else
                var next = isDemo ? Companion() : phone
                try next.accept(Wire.decode(Packet.self, data))
                let original = isDemo
                isDemo = false
                do { try save(next) } catch {
                    isDemo = original
                    throw error
                }
                notice = "Cópia salva neste aparelho."
            #endif
        }
    }
    func exportFile() {
        handle {
            #if os(macOS)
                let packet = Packet(try Journal(root).read(audit: true))
                try packet.validate()
                document = ExchangeFile(try Wire.encode(packet))
            #else
                guard !isDemo && !phone.pending.isEmpty else { throw Refusal("Sem pedidos para exportar.") }
                document = ExchangeFile(try Wire.encode(phone.reply))
            #endif
            exporting = true
        }
    }
    func write(_ event: Change) {
        handle {
            try Journal(root).record(event)
            refresh()
        }
    }
}

@main struct BenchApp: App {
    @State private var session = Session()
    var body: some Scene {
        WindowGroup(id: "review") {
            Content(session: session)
        }
        #if os(macOS)
            .defaultSize(width: 1180, height: 760)
        #endif
        #if os(macOS)
            MenuBarExtra("DevBench", systemImage: "square.3.layers.3d") {
                Brief(session: session)
            }
        #endif
    }
}

struct Content: View {
    @Bindable var session: Session
    var body: some View {
        Group {
            #if os(macOS)
                Desktop(session: session)
                    .fileImporter(isPresented: $session.pickingFolder, allowedContentTypes: [.folder]) { result in
                        if case .success(let folder) = result { session.switchTo(folder) }
                    }
                    .frame(minWidth: 900, minHeight: 600)
            #else
                Mobile(session: session)
            #endif
        }
        .task { session.start() }
        .fileImporter(
            isPresented: $session.importing, allowedContentTypes: [.json], onCompletion: session.importFile
        )
        .fileExporter(
            isPresented: $session.exporting, document: session.document, contentType: .json,
            defaultFilename: exportName
        ) { result in
            if case .failure = result { session.error = "Exportação interrompida." }
        }
        .alert(
            "DevBench",
            isPresented: Binding(
                get: { session.error != nil || session.notice != nil },
                set: {
                    if !$0 {
                        session.error = nil
                        session.notice = nil
                    }
                })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(session.error ?? session.notice ?? "")
        }
    }
    var exportName: String {
        #if os(macOS)
            "quadro-\(session.board.revision)-privado"
        #else
            "pareceres-privados"
        #endif
    }
}
