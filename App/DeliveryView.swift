import BenchCore
import SwiftUI

struct DeliveryView: View {
    let delivery: Delivery?
    let demo: Bool
    @State private var playback: Delivery?
    @State private var selected: DeliveryReceipt?
    @State private var error: String?

    private var shown: Delivery? { delivery ?? (demo ? playback : nil) }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("Simulação local", systemImage: "shippingbox").font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if demo && delivery == nil {
                    Menu {
                        ForEach(DeliveryStage.allCases, id: \.self) { stage in
                            Button((stage == .pending ? "A · " : "B · ") + stage.label) { replay(stage) }
                        }
                    } label: {
                        Label("Etapa", systemImage: "play.circle")
                    }
                }
            }
            if let error { Text(error).foregroundStyle(.red) }
            if !demo && delivery == nil {
                ContentUnavailableView(
                    "Sem acompanhamento", systemImage: "shippingbox",
                    description: Text("Abra um quadro com os recibos de demonstração."))
            }
            if let timeline = shown {
                if let current = timeline.current {
                    TimelineView(.periodic(from: .now, by: 10)) { context in
                        Answer(build: current, now: Int64(context.date.timeIntervalSince1970))
                    }
                    if !current.receipts.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Recibos da revisão \(current.name)").font(.headline)
                            ForEach(current.receipts) { item in
                                Button {
                                    selected = current.receipt(at: item.reference)
                                } label: {
                                    ReceiptRow(item: item)
                                }.buttonStyle(.plain)
                                if item != current.receipts.last { Divider() }
                            }
                        }
                    }
                } else {
                    ContentUnavailableView("Aguardando outra revisão", systemImage: "clock")
                }
                if !timeline.history.isEmpty {
                    Divider()
                    Text("Histórico").font(.headline)
                    ForEach(timeline.history.reversed()) { previous in
                        PastCandidate(build: previous)
                    }
                }
                Text("Dados fictícios. O DevBench não instala nem publica builds.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .onAppear {
                if demo && delivery == nil && playback == nil { replay(.available) }
            }
            .sheet(item: $selected) { receipt in ReceiptDetail(receipt: receipt) }
    }
    private func replay(_ stage: DeliveryStage) {
        do {
            playback = try DeliveryDemo.sample(until: stage).delivery
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

private struct Answer: View {
    let build: Candidate
    let now: Int64
    var body: some View {
        let ready = build.isAvailable(at: now)
        VStack(alignment: .leading, spacing: 9) {
            Text("Posso instalar a revisão \(build.name)?").font(.subheadline.weight(.medium))
            Label {
                Text(build.answer(at: now)).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: ready ? "checkmark.circle.fill" : "clock.fill")
                    .foregroundStyle(ready ? Color.green : Color.orange)
            }
            if let last = build.receipts.last {
                Text(
                    "Último registro · \(last.observed.date.formatted(date: .abbreviated, time: .standard))"
                )
                .font(.footnote).foregroundStyle(.secondary)
            }
            Text("Commit \(build.key.revision.sha.prefix(10))").font(.caption.monospaced())
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background((ready ? Color.green : Color.orange).opacity(0.1), in: .rect(cornerRadius: 17))
    }
}
private struct ReceiptRow: View {
    let item: DeliveryReceipt
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.stage.label).font(.body.weight(.medium))
                Text(item.source).font(.footnote).foregroundStyle(.secondary)
                if size.isAccessibilitySize { time }
            }
            Spacer(minLength: 0)
            if !size.isAccessibilitySize { time }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
        }.contentShape(Rectangle()).frame(minHeight: 44)
            .accessibilityElement(children: .combine).accessibilityHint("Consultar recibo")
    }
    private var time: some View {
        Text(item.observed.date, format: .dateTime.hour().minute().second()).monospacedDigit().font(.footnote)
    }
}
private struct PastCandidate: View {
    let build: Candidate
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Revisão \(build.name) · substituída", systemImage: "clock.arrow.circlepath")
                .font(.body.weight(.medium))
            Text("Última etapa · \(build.stage.label)").font(.footnote).foregroundStyle(.secondary)
            ForEach(build.feedback) { note in
                Text("“\(note.note)”").italic().fixedSize(horizontal: false, vertical: true)
                Text(
                    "Parecer visual de \(build.name) · \(note.created.date.formatted(date:.omitted,time:.standard))"
                )
                .font(.footnote).foregroundStyle(.secondary)
            }
            Text("Somente histórico. Nenhuma ação autorizada.").font(.footnote.weight(.medium))
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ReceiptDetail: View {
    let receipt: DeliveryReceipt
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Revisão \(receipt.key.revision.version) · \(receipt.stage.label)").font(.title2.bold())
                    Text(receipt.source)
                    Text(receipt.observed.date.formatted(date: .long, time: .standard))
                    Divider()
                    Text(receipt.signal).font(.body.monospaced()).textSelection(.enabled)
                    Text("Referência local").font(.headline)
                    Text(verbatim: receipt.reference).textSelection(.enabled)
                    Text("Commit").font(.headline)
                    Text(receipt.key.revision.sha).font(.caption.monospaced()).textSelection(.enabled)
                    Text("SHA-256 da evidência").font(.headline)
                    Text(receipt.key.artifact).font(.caption.monospaced()).textSelection(.enabled)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
            }
            .navigationTitle("Recibo simulado")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Concluir") { dismiss() } } }
        }
        #if os(macOS)
            .frame(width: 500, height: 500)
        #endif
    }
}

#Preview("A/B • disponível") {
    ScrollView { DeliveryView(delivery: try? DeliveryDemo.sample().delivery, demo: true).padding(20) }
        #if os(macOS)
            .frame(width: 560, height: 780)
        #endif
}
#Preview("A/B • processando") {
    ScrollView {
        DeliveryView(delivery: try? DeliveryDemo.sample(until: .processing).delivery, demo: true).padding(20)
    }
}
#Preview("A/B • recibo") {
    if let receipt = try? DeliveryDemo.sample().delivery?.current?.receipts.last {
        ReceiptDetail(receipt: receipt)
    }
}
#Preview("A/B • cópia antiga e texto grande") {
    ScrollView {
        DeliveryView(delivery: try? DeliveryDemo.sample(now: Wire.now - 1000).delivery, demo: false).padding(20)
    }
    .dynamicTypeSize(.accessibility2)
    .preferredColorScheme(.dark)
}
#Preview("A/B • sem acompanhamento") {
    DeliveryView(delivery: nil, demo: false).padding(20)
}
