import BenchCore
import ImageIO
import SwiftUI

extension Target {
    var display: String {
        switch self {
        case .fixture: "Exemplo ilustrativo"
        case .simulator: "Simulador"
        case .mac: "Mac"
        case .device: "Aparelho físico"
        case .catalog: "Catálogo"
        }
    }
}
extension Action {
    var display: String {
        switch self {
        case .review: "Revisão visual"
        case .retest: "Repetir teste"
        case .mockUpload: "Upload simulado"
        }
    }
}
extension Int64 {
    var date: Date { Date(timeIntervalSince1970: Double(self)) }
}
extension Card {
    var status: String {
        switch proof?.result {
        case .passed: "Para revisar"
        case .failed: "Falha"
        case .inconclusive: "Inconclusivo"
        case nil: "Sem recibo"
        }
    }
    var symbol: String {
        switch proof?.result {
        case .passed: "eye"
        case .failed: "exclamationmark.triangle.fill"
        case .inconclusive: "questionmark.circle"
        case nil: "circle.dashed"
        }
    }
    var tint: Color {
        switch proof?.result {
        case .passed: .blue
        case .failed: .orange
        default: .secondary
        }
    }
}

struct Headline: View {
    let card: Card
    var body: some View {
        HStack(spacing: 14) {
            Image(
                systemName: card.proof?.beforePNG == nil ? "doc.text.magnifyingglass" : "photo.on.rectangle.angled"
            )
            .font(.title2).foregroundStyle(.indigo).frame(width: 48, height: 48)
            .background(.indigo.opacity(0.12), in: .rect(cornerRadius: 13)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(card.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                Text("v\(card.revision.version)  ·  \(card.revision.sha.prefix(10))")
                    .font(.subheadline.monospaced()).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}
struct WorkRow: View {
    let card: Card
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: card.symbol).foregroundStyle(card.tint).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(card.title).font(.headline)
                Text(card.status).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.vertical, 5)
    }
}
struct Capture: View {
    let bytes: Data
    let label: String
    var body: some View {
        VStack(spacing: 6) {
            if let source = CGImageSourceCreateWithData(bytes as CFData, nil),
                let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
            {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary))
            }
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}
struct Comparison: View {
    let before, after: Data
    @State private var zoom = false
    @State private var candidate = true
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        Button {
            zoom = true
        } label: {
            let layout =
                type.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                Capture(bytes: before, label: "Antes")
                Capture(bytes: after, label: "Candidata")
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ampliar comparação de imagens")
        .sheet(isPresented: $zoom) {
            VStack(spacing: 20) {
                Picker("Comparar", selection: $candidate) {
                    Text("Antes").tag(false)
                    Text("Candidata").tag(true)
                }.pickerStyle(.segmented).frame(maxWidth: 320)
                Capture(bytes: candidate ? after : before, label: candidate ? "Candidata" : "Antes")
                Button("Concluir") { zoom = false }.keyboardShortcut(.defaultAction)
            }.padding(24)
                #if os(macOS)
                    .frame(width: 700, height: 530)
                #endif
        }
    }
}
struct CheckRows: View {
    let proof: Proof
    var body: some View {
        LabeledContent("Origem", value: proof.target.display)
        LabeledContent("Passaram", value: proof.passed.formatted())
        LabeledContent("Falharam", value: proof.failed.formatted())
            .foregroundStyle(proof.failed > 0 ? Color.orange : .primary)
        if proof.skipped > 0 { LabeledContent("Ignorados", value: proof.skipped.formatted()) }
        if proof.target != .device {
            Label("Aparelho físico não verificado", systemImage: "iphone.slash").foregroundStyle(.secondary)
        }
    }
}
struct Fingerprint: View {
    let card: Card
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Commit").font(.headline)
            Text(card.revision.sha).font(.caption.monospaced()).textSelection(.enabled)
            if let key = card.key {
                Text("SHA-256 do recibo").font(.headline)
                Text(key.artifact).font(.caption.monospaced()).textSelection(.enabled)
                Text("Geração \(key.sequence)").font(.caption).foregroundStyle(.secondary)
            }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Comparação • trilha") {
    if let proof = try? Demo.sample().cards["mapa"]?.proof,
        let before = proof.beforePNG, let after = proof.afterPNG
    {
        Comparison(before: before, after: after).padding()
    }
}
#Preview("Sem recibo • nome extenso") {
    LongExample().environment(\.dynamicTypeSize, .accessibility2)
}
struct LongExample: View {
    var body: some View {
        VStack(alignment: .leading) {
            Text("Percurso de observação da serra entre nascentes e florestas de araucárias")
                .font(.title2.bold())
            ContentUnavailableView(
                "Sem recibo", systemImage: "doc.badge.clock",
                description: Text("Aguardando evidência desta revisão."))
        }.padding()
    }
}
