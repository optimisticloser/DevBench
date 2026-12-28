#if os(iOS)
    import SwiftUI
    import BenchCore

    extension Decision {
        fileprivate var caption: String {
            switch status {
            case .revoked: "Revogada"
            case .spent: "Usada"
            case .open: expires > Wire.now ? "Até " + expires.date.formatted() : "Expirada"
            }
        }
    }
    struct Mobile: View {
        let session: Session
        var body: some View {
            TabView {
                Tab("Frentes", systemImage: "square.3.layers.3d") {
                    NavigationStack {
                        List {
                            if let packet = session.phone.snapshot {
                                Section { Freshness(packet: packet, demo: session.isDemo) }
                                Section("Para acompanhar") {
                                    ForEach(packet.cards) { card in
                                        NavigationLink(value: card.id) { WorkRow(card: card) }
                                    }
                                }
                                Section("Reservas na exportação") {
                                    if packet.resources.isEmpty { Text("Nenhuma").foregroundStyle(.secondary) }
                                    ForEach(packet.resources, id: \.self) { Text($0.rawValue.capitalized) }
                                }
                            } else {
                                ContentUnavailableView("Nenhum quadro", systemImage: "square.stack.3d.up")
                            }
                            Button("Importar quadro privado…", systemImage: "arrow.down.doc") {
                                session.importing = true
                            }
                        }
                        .navigationTitle("DevBench")
                        .navigationDestination(for: String.self) { id in
                            if let card = session.phone.snapshot?.cards.first(where: { $0.id == id }) {
                                MobileReview(session: session, card: card)
                            } else {
                                ContentUnavailableView("Frente indisponível", systemImage: "doc.badge.clock")
                            }
                        }
                        .toolbar {
                            Button("Importar quadro", systemImage: "square.and.arrow.down") {
                                session.importing = true
                            }
                        }
                    }
                }
                if session.isDemo || session.phone.snapshot?.delivery != nil {
                    Tab("Instalação", systemImage: "shippingbox") {
                        NavigationStack {
                            ScrollView {
                                DeliveryView(delivery: session.phone.snapshot?.delivery, demo: session.isDemo)
                                    .padding(20)
                            }
                            .navigationTitle("Instalação")
                            .navigationBarTitleDisplayMode(.inline)
                        }
                    }
                }
                Tab("Saída", systemImage: "tray.and.arrow.up") {
                    Outbox(session: session)
                }.badge(session.phone.pending.count)
            }
        }
    }
    struct Freshness: View {
        let packet: Packet
        let demo: Bool
        var body: some View {
            TimelineView(.periodic(from: .now, by: 15)) { t in
                let stale = t.date.timeIntervalSince(packet.exported.date) >= 900
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        demo ? "Demonstração" : "Cópia offline",
                        systemImage: demo ? "square.stack.3d.up" : "lock.fill"
                    )
                    .font(.headline).foregroundStyle(.indigo)
                    Text("Exportação \(packet.exported.date.formatted()) · #\(packet.revision)")
                        .font(.footnote).foregroundStyle(.secondary)
                    if stale {
                        Text("Cópia antiga. Importe outra para enviar um parecer.").foregroundStyle(.orange)
                    }
                }
            }
        }
    }
    struct MobileReview: View {
        let session: Session
        let card: Card
        @State private var note = ""
        @State private var request: Action?
        @State private var saved = false
        var body: some View {
            ScrollViewReader { proxy in
                List {
                    Section {
                        Headline(card: card)
                        if card.proof?.result == .failed || card.proof?.result == .inconclusive {
                            Label(card.status, systemImage: card.symbol).font(.headline).foregroundStyle(.orange)
                        }
                        if let packet = session.phone.snapshot { Freshness(packet: packet, demo: session.isDemo) }
                    }
                    if let proof = card.proof {
                        if let before = proof.beforePNG, let after = proof.afterPNG {
                            Section("Comparação") { Comparison(before: before, after: after) }
                        }
                        Section("Critério de aceitação") { Text(card.goal) }
                        Section("Recibo") { CheckRows(proof: proof) }
                    } else {
                        Section("Critério de aceitação") { Text(card.goal) }
                        ContentUnavailableView("Sem recibo", systemImage: "doc.badge.clock")
                    }
                    DisclosureGroup("Identificação da revisão") { Fingerprint(card: card) }
                    if let key = card.key {
                        if let decisions = session.phone.snapshot?.decisions?.filter({ $0.key == key }),
                            !decisions.isEmpty
                        {
                            Section("Autorizações no Mac ao exportar") {
                                ForEach(decisions) { decision in
                                    LabeledContent(decision.action.display, value: decision.caption)
                                }
                            }
                        }
                        Section {
                            TextField("O que você observou?", text: $note, axis: .vertical).lineLimit(2...6)
                            if card.canReview {
                                Button("Aprovar visual no parecer") { request = .review }
                            }
                            Button("Pedir novo teste") { request = .retest }
                            if saved {
                                Label("Parecer na saída", systemImage: "checkmark.circle.fill").foregroundStyle(
                                    .green)
                            }
                        } header: {
                            Text("Minha decisão")
                        } footer: {
                            Text(
                                session.isDemo
                                    ? "Exemplo em memória. Importe um quadro para guardar e exportar pareceres."
                                    : "Fica na saída até a confirmação do Mac. Não executa comandos nem autoriza publicação."
                            )
                        }
                        .id("decision")
                        .confirmationDialog(
                            "Confirmar parecer?",
                            isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } }),
                            titleVisibility: .visible
                        ) {
                            if let action = request {
                                Button(action.display) {
                                    session.handle {
                                        var copy = session.phone
                                        try copy.enqueue(
                                            key, action: action, note: note.isEmpty ? action.display : note)
                                        try session.save(copy)
                                        note = ""
                                        saved = true
                                    }
                                }
                            }
                        } message: {
                            Text(
                                "v\(key.revision.version) · \(key.revision.sha.prefix(10)) · recibo \(key.artifact.prefix(12))"
                            )
                        }
                    }
                }
                .navigationTitle("Revisão")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.hidden, for: .tabBar)
                .scrollDismissesKeyboard(.interactively)
                .toolbar {
                    if card.proof != nil {
                        Button("Parecer", systemImage: "text.bubble") {
                            withAnimation { proxy.scrollTo("decision", anchor: .top) }
                        }
                        .accessibilityLabel("Ir para o parecer")
                    }
                }
            }
        }
    }

    struct Outbox: View {
        let session: Session
        var body: some View {
            NavigationStack {
                List {
                    if session.phone.pending.isEmpty {
                        ContentUnavailableView(
                            "Saída vazia", systemImage: "tray",
                            description: Text("Seus pareceres aparecerão aqui."))
                    } else {
                        Section {
                            ForEach(session.phone.pending) { item in
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(item.action.display).font(.headline)
                                    Text(item.note)
                                    Text("\(item.key.revision.stream) · \(item.key.revision.sha.prefix(10))")
                                        .font(.footnote.monospaced()).foregroundStyle(.secondary)
                                    if !(session.phone.snapshot?.cards.contains { $0.key == item.key } ?? false) {
                                        Text("Revisão substituída").foregroundStyle(.orange)
                                    }
                                }.swipeActions {
                                    Button("Descartar", role: .destructive) {
                                        session.handle {
                                            var next = session.phone
                                            next.discard(item.id)
                                            try session.save(next)
                                        }
                                    }
                                }
                            }
                        } footer: {
                            Text("Descartar remove só a cópia local. Não cancela arquivos já entregues.")
                        }
                        Button("Exportar pareceres…", systemImage: "square.and.arrow.up") { session.exportFile() }
                            .disabled(session.isDemo)
                    }
                    Section("Confirmação") {
                        Text(
                            "Depois da importação no Mac, traga o quadro atualizado. Os pedidos recebidos sairão desta lista."
                        )
                        Button("Importar quadro…") { session.importing = true }
                    }
                }.navigationTitle("Saída")
            }
        }
    }
    @MainActor private func example() -> Session {
        let session = Session()
        if let board = try? Demo.sample() { try? session.phone.accept(Packet(board)) }
        return session
    }
    #Preview("iPhone • revisão") {
        let s = example()
        if let card = s.phone.snapshot?.cards.first {
            NavigationStack { MobileReview(session: s, card: card) }
        }
    }
    #Preview("iPhone • falha no escuro") {
        let s = example()
        if let card = s.phone.snapshot?.cards.first(where: { $0.proof?.result == .failed }) {
            NavigationStack { MobileReview(session: s, card: card) }.preferredColorScheme(.dark)
        }
    }
    #Preview("iPhone • saída vazia") { Outbox(session: Session()) }
#endif
