import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum Demo {
    // Small, deterministic illustration used to exercise the PNG evidence path.
    static func trail(_ fixed: Bool) throws -> Data {
        let data = NSMutableData()
        guard
            let c = CGContext(
                data: nil, width: 600, height: 324, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let writer = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else {
            throw Refusal("Não foi possível montar o exemplo.")
        }
        c.setFillColor(red: 0.87, green: 0.94, blue: 0.91, alpha: 1)
        c.fill(CGRect(x: 0, y: 0, width: 600, height: 324))
        c.setStrokeColor(red: 0.68, green: 0.84, blue: 0.76, alpha: 1)
        for n in 0...15 {
            let v = CGFloat(n * 27)
            c.strokeEllipse(in: CGRect(x: 320 - v, y: 55 - v * 0.62, width: v * 2, height: v * 1.42))
        }
        c.move(to: CGPoint(x: 40, y: 45))
        c.addCurve(to: CGPoint(x: 348, y: 181), control1: CGPoint(x: 270, y: 38), control2: CGPoint(x: 78, y: 298))
        c.addCurve(
            to: CGPoint(x: 515, y: 253), control1: CGPoint(x: 516, y: 46), control2: CGPoint(x: 429, y: 245))
        c.setLineCap(.round)
        c.setLineWidth(12)
        c.setStrokeColor(red: 0.08, green: 0.36, blue: 0.56, alpha: 1)
        c.strokePath()
        for (x, y) in [(40, 45), (fixed ? 515 : 567, fixed ? 253 : 289)] {
            c.setFillColor(gray: 1, alpha: 1)
            c.fillEllipse(in: CGRect(x: x - 25, y: y - 25, width: 50, height: 50))
            c.setFillColor(red: 0.82, green: 0.25, blue: 0.11, alpha: 1)
            c.fillEllipse(in: CGRect(x: x - 16, y: y - 16, width: 32, height: 32))
        }
        guard let image = c.makeImage() else { throw Refusal("Imagem indisponível.") }
        CGImageDestinationAddImage(writer, image, nil)
        try require(CGImageDestinationFinalize(writer), "PNG indisponível.")
        return data as Data
    }
    public static func changes(at time: Int64) throws -> [(String, Change)] {
        let first = Revision("mapa", "0.4.2", String(repeating: "a7", count: 20))
        let second = Revision("offline", "0.4.2", first.sha)
        let third = Revision("trilhas", "0.4.2", first.sha)
        return [
            (
                UUID().uuidString,
                .plan(
                    first, title: "Chegada no mapa",
                    goal: "O marcador deve coincidir com a ponta da trilha, mesmo após ampliar o mapa.")
            ),
            (
                "offline",
                .plan(second, title: "Leitura sem conexão", goal: "Reabrir o percurso salvo sem acesso à rede.")
            ),
            (
                "trilhas",
                .plan(
                    third, title: "Nomes de trilhas",
                    goal: "Verificar se o nome inteiro continua legível com texto ampliado.")
            ),
            (
                "amostra",
                .evidence(
                    Proof(
                        first, .fixture, .passed, 3, 0, started: time - 36, ended: time - 29,
                        before: try trail(false), after: try trail(true)))
            ),
            ("falha", .evidence(Proof(second, .fixture, .failed, 1, 1, started: time - 20, ended: time - 10))),
            ("reserva", .claim(.simulator, stream: "offline", holder: "exemplo", seconds: 600)),
        ]
    }
    public static func seed(_ journal: Journal) throws {
        if try journal.read().revision == 0 {
            let now = Wire.now
            try journal.batch(changes(at: now), at: now, onlyIfEmpty: true)
        }
    }
    public static func sample() throws -> Board {
        let now = Wire.now
        var board = Board()
        for (id, change) in try changes(at: now) { try board.apply(Entry(id: id, at: now, change: change)) }
        return board
    }
}
