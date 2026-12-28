#if os(macOS)
    import SwiftUI
    import BenchCore

    enum Page: Hashable {
        case review, inbox, resources, delivery
        case stream(String)
    }

    struct Brief: View {
        let session: Session
        @Environment(\.openWindow) private var openWindow
        var body: some View {
            Text(session.isDemo ? "DevBench · Demonstração" : "DevBench · Local")
            Text("\(session.board.ordered.filter(\.canReview).count) para revisar")
            Text("\(session.board.active().count) reservas vigentes")
            Button("Abrir quadro") {
                openWindow(id: "review")
                NSApp.activate(ignoringOtherApps: true)
            }
            Button("Atualizar") { session.refresh() }
            Divider()
            Button("Encerrar") { NSApp.terminate(nil) }
        }
    }
    struct Desktop: View {
        let session: Session
        @State private var page: Page? = .review
        @State private var inspector = true
        @State private var query = ""
        var filtered: [Card] {
            session.board.ordered.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
        }
        var selected: Card? {
            if case .stream(let key) = page { return session.board.cards[key] }
            return nil
        }
        var body: some View {
            NavigationSplitView {
                List(selection: $page) {
                    Section("DevBench") {
                        Label("Visão geral", systemImage: "square.grid.2x2").tag(Page.review)
                        if session.isDemo || session.board.delivery != nil {
                            Label("Instalação", systemImage: "shippingbox").tag(Page.delivery)
                        }
                        Label("Pareceres", systemImage: "tray").badge(session.board.requests.count).tag(Page.inbox)
                        Label("Recursos", systemImage: "externaldrive").tag(Page.resources)
                    }
                    Section("Frentes") {
                        ForEach(filtered) { card in
                            Label(card.title, systemImage: card.symbol).tag(Page.stream(card.id))
                        }
                    }
                }
                .navigationSplitViewColumnWidth(min: 180, ideal: 218, max: 285)
                .safeAreaInset(edge: .bottom) {
                    Label(session.isDemo ? "Demonstração" : "Diário local", systemImage: "lock.fill")
                        .font(.callout).foregroundStyle(.secondary).padding()
                }
            } detail: {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        switch page {
                        case .delivery:
                            DeliveryView(delivery: session.board.delivery, demo: session.isDemo)
                        case .resources: Resources(session: session)
                        case .inbox: Inbox(session: session) { page = .stream($0) }
                        case .stream:
                            if let selected {
                                Review(card: selected)
                            } else {
                                ContentUnavailableView("Selecione uma frente", systemImage: "sidebar.left")
                            }
                        default:
                            Overview(board: session.board, cards: filtered) { page = .stream($0) }
                        }
                    }.padding(24).frame(maxWidth: 860, alignment: .leading)
                }
                .inspector(isPresented: $inspector) {
                    Details(session: session, card: selected)
                        .inspectorColumnWidth(min: 232, ideal: 286, max: 400)
                }
            }
            .navigationTitle("DevBench")
            .searchable(text: $query, prompt: "Buscar frente")
            .toolbar {
                ToolbarItemGroup {
                    Menu {
                        Button("Abrir pasta do CLI…") { session.pickingFolder = true }
                        Button("Abrir demonstração") { session.switchTo(Journal.demoFolder) }
                        Divider()
                        Button("Exportar quadro privado…") { session.exportFile() }
                        Button("Importar pareceres…") { session.importing = true }
                    } label: {
                        Label("Arquivos", systemImage: "folder")
                    }
                    Button("Atualizar", systemImage: "arrow.clockwise") { session.refresh() }
                        .keyboardShortcut("r")
                    Button("Inspetor", systemImage: "sidebar.right") { inspector.toggle() }
                }
            }
            .onChange(of: page) { old, current in
                if current == .delivery { inspector = false } else if old == .delivery { inspector = true }
            }
            .onChange(of: session.board.workspace) { page = .review }
            .task(id: session.loaded) {
                guard session.loaded, ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1"
                else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(10))
                    if !Task.isCancelled { session.refresh(ifChanged: true) }
                }
            }
        }
    }
    struct Overview: View {
        let board: Board
        let cards: [Card]
        let open: (String) -> Void
        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text("Visão geral").font(.largeTitle.bold())
                if board.updated > 0 {
                    Text("Último evento \(board.updated.date.formatted()) · Local").foregroundStyle(.secondary)
                }
            }
            if let first = cards.first(where: \.canReview) {
                Button {
                    open(first.id)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "eye").font(.title2).foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Para revisar").font(.headline)
                            Text(first.title)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.padding(16).background(.blue.opacity(0.1), in: .rect(cornerRadius: 14))
                }.buttonStyle(.plain)
            }
            Text("Frentes").font(.title2.bold())
            if cards.isEmpty { ContentUnavailableView("Sem frentes", systemImage: "rectangle.stack") }
            VStack(spacing: 0) {
                ForEach(cards) { card in
                    Button {
                        open(card.id)
                    } label: {
                        HStack {
                            WorkRow(card: card)
                            Spacer()
                            Text(card.revision.version).monospacedDigit().foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }.padding(.vertical, 6).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider()
                }
            }
            Text("Atividade").font(.title2.bold())
            VStack(alignment: .leading, spacing: 14) {
                ForEach(board.recent.prefix(8)) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: "circle.fill").font(.system(size: 7)).foregroundStyle(.blue)
                        Text(item.label)
                        Text(board.cards[item.stream]?.title ?? item.stream).foregroundStyle(.secondary).lineLimit(
                            1)
                        Spacer()
                        Text(item.at.date, style: .time).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
        }
    }
    struct Review: View {
        let card: Card
        var body: some View {
            Headline(card: card)
            if let proof = card.proof {
                if let before = proof.beforePNG, let after = proof.afterPNG {
                    Comparison(before: before, after: after)
                }
                Text("Critério de aceitação").font(.title2.bold())
                Text(card.goal).textSelection(.enabled)
                Divider()
                Text("Recibo").font(.title2.bold())
                VStack(alignment: .leading, spacing: 12) { CheckRows(proof: proof) }
                LabeledContent("Fim", value: proof.ended.date.formatted())
            } else {
                Text(card.goal)
                ContentUnavailableView("Aguardando evidência", systemImage: "doc.badge.clock")
            }
        }
    }
    struct Details: View {
        let session: Session
        let card: Card?
        @State private var confirmation: BindingKey?
        @State private var decision: Action = .review
        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let card {
                        Label(card.status, systemImage: card.symbol).font(.title2.bold()).foregroundStyle(
                            card.tint)
                        Fingerprint(card: card)
                        Divider()
                        if let key = card.key {
                            if card.canReview {
                                Button("Autorizar revisão local") {
                                    decision = .review
                                    confirmation = key
                                }
                                .buttonStyle(.borderedProminent).controlSize(.large)
                            }
                            Button("Autorizar novo teste") {
                                decision = .retest
                                confirmation = key
                            }
                            ForEach(session.board.requests.filter { $0.key == key }) { item in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.action.display).font(.headline)
                                    Text(item.note).textSelection(.enabled)
                                }
                            }
                            Text("Válida por 10 minutos para uma simulação. Não publica nem envia builds.")
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Próximo passo").font(.headline)
                            Text("Registre um recibo completo para esta revisão.")
                        }
                        ForEach(
                            session.board.grants.values.filter { $0.key.revision.stream == card.id }
                                .sorted { $0.expires > $1.expires }
                        ) { grant in
                            GrantLine(session: session, grant: grant)
                        }
                    } else {
                        Label("Diário local", systemImage: "square.3.layers.3d").font(.title2.bold())
                        HStack {
                            Text("Eventos")
                            Spacer()
                            Text(session.board.revision.formatted()).monospacedDigit()
                        }
                        HStack {
                            Text("Pareceres")
                            Spacer()
                            Text(session.board.requests.count.formatted()).monospacedDigit()
                        }
                        Divider()
                        if let failed = session.board.ordered.first(where: { $0.proof?.result == .failed }),
                            let proof = failed.proof
                        {
                            Label("Precisa de atenção", systemImage: "exclamationmark.triangle.fill")
                                .font(.headline).foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(failed.title).font(.headline)
                                Text(failed.goal).fixedSize(horizontal: false, vertical: true)
                                Text("Falhas registradas · \(proof.failed)").foregroundStyle(.secondary)
                            }
                            Divider()
                        }
                        Label("Revisão no iPhone", systemImage: "iphone").font(.headline)
                        Button("Exportar quadro privado…") { session.exportFile() }
                            .controlSize(.large).buttonStyle(.borderedProminent)
                        Button("Importar pareceres…") { session.importing = true }
                        Text("Inclui títulos, critérios e imagens. Confira o destino antes de salvar.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            }
            .confirmationDialog(
                "Autorizar apenas esta revisão?",
                isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }),
                titleVisibility: .visible
            ) {
                if let key = confirmation {
                    Button("\(decision.display) · v\(key.revision.version) · \(key.revision.sha.prefix(10))") {
                        session.write(.grant(key, decision, seconds: 600))
                    }
                }
            } message: {
                if let key = confirmation { Text("Recibo \(key.artifact.prefix(16)) · geração \(key.sequence)") }
            }
        }
    }
    struct GrantLine: View {
        let session: Session
        let grant: Grant
        var body: some View {
            TimelineView(.periodic(from: .now, by: 10)) { t in
                let status = session.board.status(grant, now: Int64(t.date.timeIntervalSince1970))
                VStack(alignment: .leading) {
                    Text(grant.action.display).font(.headline)
                    Text(status).foregroundStyle(.secondary)
                    if status == "Vigente" {
                        Button("Revogar", role: .destructive) { session.write(.revoke(grant.id)) }
                    }
                }
            }
        }
    }
    struct Resources: View {
        let session: Session
        var body: some View {
            Text("Recursos").font(.largeTitle.bold())
            if let free = session.freeBytes {
                LabeledContent(
                    "Disponível no volume do diário",
                    value: ByteCountFormatter.string(fromByteCount: free, countStyle: .file))
            }
            Text("Reservas do quadro").font(.title2.bold())
            TimelineView(.periodic(from: .now, by: 5)) { t in
                let busy = session.board.active(Int64(t.date.timeIntervalSince1970))
                ForEach(Resource.allCases, id: \.self) { resource in
                    HStack {
                        Label(resource.rawValue.capitalized, systemImage: "cpu")
                        Spacer()
                        if let lease = busy.first(where: { $0.resource == resource }) {
                            Text(lease.holder)
                            Text("até \(lease.until.date,style:.time)").foregroundStyle(.secondary)
                        } else {
                            Text("Sem reserva").foregroundStyle(.secondary)
                        }
                    }
                    Divider()
                }
            }
            Text(
                "Uma reserva coordena quem usa este diário. O CLI verifica espaço nos dois volumes e processos de build antes da reserva."
            )
            .foregroundStyle(.secondary)
        }
    }
    struct Inbox: View {
        let session: Session
        let open: (String) -> Void
        var body: some View {
            Text("Pareceres").font(.largeTitle.bold())
            Button("Importar do iPhone…") { session.importing = true }
            if session.board.requests.isEmpty {
                ContentUnavailableView("Nenhum parecer recebido", systemImage: "tray")
            }
            ForEach(session.board.requests.reversed()) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(item.action.display) · \(item.key.revision.stream)").font(.headline)
                    Text(item.note).textSelection(.enabled)
                    Text("\(item.key.revision.sha.prefix(10)) · \(item.created.date.formatted())").foregroundStyle(
                        .secondary)
                    if session.board.cards[item.key.revision.stream]?.key != item.key {
                        Text("Revisão anterior").foregroundStyle(.orange)
                    } else {
                        Button("Examinar evidência") { open(item.key.revision.stream) }
                    }
                }
                Divider()
            }
        }
    }

    #Preview("Mac • atividade local") {
        let model = Session()
        let _ = model.board = (try? Demo.sample()) ?? Board()
        Desktop(session: model).frame(width: 1180, height: 740)
    }
#endif
