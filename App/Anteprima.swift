#if DEBUG
import AppKit
import SwiftUI

/// Fotogrammi per README e social: interfaccia, molle e gesto veri, con dati inventati. Uso: `Marea --anteprima CARTELLA`.
@MainActor
enum Anteprima {
    static let scena = CGSize(width: 760, height: 460), alSecondo = 100.0 / 3

    static func genera(in cartella: URL) throws {
        try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let archivio = Archivio(); archivio.caricaEsempi()
        let l = Liquido(); l.altezzaSchermo = scena.height
        l.altezzaContenuto = Double(archivio.servizi.count) * Riga.altezza + Riga.margine * 2
        let alto = scena.height / 2 - l.altezzaContenuto / 2 + Riga.margine
        func riga(_ s: Servizio) -> CGPoint { CGPoint(x: 72, y: alto + (Double(archivio.servizi.firstIndex(of: s)!) + 0.5) * Riga.altezza + 4) }
        // (istante, posizione): il cursore si ferma quando due tappe coincidono.
        let tappe: [(Double, CGPoint)] = [
            (0, .init(x: 210, y: 90)), (0.3, .init(x: 210, y: 90)), (0.9, .init(x: 1, y: 42)), (1.05, .init(x: 1, y: 42)),
            (1.75, .init(x: 1, y: 225)), (2.3, riga(.claude)), (3.4, riga(.claude)), (3.7, riga(.higgsfield)), (4.7, riga(.higgsfield)),
            (5.0, riga(.ram)), (5.9, riga(.ram)), (6.4, .init(x: 300, y: 330)), (7.4, .init(x: 300, y: 330))]
        var gesto = GestoBordo(), n = 0, passato = 0.0
        while passato < tappe.last!.0 {
            let p = posizione(passato, tappe)
            if l.fase != .aperto {
                if p.x < 3, passato < 3 {
                    let a = gesto.muovi(y: p.y, tempo: passato, altezza: scena.height)
                    if a >= 1 { l.vai(.aperto, cursore: scena.height / 2) }
                    else if a > 0.25 { l.vai(.goccia, cursore: scena.height / 2, crescita: a) }
                }
            } else if !l.contiene(p, margine: 22) { l.vai(.chiuso) }
            for s in archivio.servizi { archivio.evidenzia(s, false) }
            if l.fase == .aperto, l.contiene(p), l.w.valore > 100 {
                let i = Int((p.y - alto) / Riga.altezza)
                if archivio.servizi.indices.contains(i) { archivio.evidenzia(archivio.servizi[i], true) }
            }
            try scrivi(Scrivania(liquido: l, archivio: archivio, cursore: p).frame(width: scena.width, height: scena.height),
                       cartella.appendingPathComponent(String(format: "f%04d.png", n)))
            l.avanza(1 / alSecondo); passato += 1 / alSecondo; n += 1
        }
        l.vai(.aperto, cursore: scena.height / 2)
        for _ in 0..<120 { l.avanza(1.0 / 60) }
        l.altezzaSchermo = 320; l.vai(.aperto, cursore: 160)
        for _ in 0..<120 { l.avanza(1.0 / 60) }
        archivio.evidenzia(.claude, true)
        try scrivi(Copertina(liquido: l, archivio: archivio).frame(width: 640, height: 320), cartella.appendingPathComponent("social.png"))
        print("\(n) fotogrammi")
    }

    private static func posizione(_ t: Double, _ tappe: [(Double, CGPoint)]) -> CGPoint {
        guard let i = tappe.lastIndex(where: { $0.0 <= t }), i + 1 < tappe.count else { return tappe.last!.1 }
        let (a, b) = (tappe[i], tappe[i + 1]), u = (t - a.0) / (b.0 - a.0), k = u * u * (3 - 2 * u)
        return CGPoint(x: a.1.x + (b.1.x - a.1.x) * k, y: a.1.y + (b.1.y - a.1.y) * k)
    }

    private static func scrivi(_ v: some View, _ url: URL) throws {
        let r = ImageRenderer(content: v); r.scale = 2; r.isOpaque = true
        guard let i = r.cgImage, let d = NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try d.write(to: url)
    }
}

private let sfondo = LinearGradient(colors: [Color(red: 0.99, green: 0.72, blue: 0.52), Color(red: 0.86, green: 0.47, blue: 0.55), Color(red: 0.33, green: 0.31, blue: 0.56)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing)

private struct Scrivania: View {
    let liquido: Liquido, archivio: Archivio, cursore: CGPoint
    var body: some View {
        ZStack(alignment: .topLeading) {
            sfondo
            RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.93)).frame(width: 500, height: 330).offset(x: 215, y: 70)
            HStack(spacing: 7) { ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.8)).frame(width: 10, height: 10) } }
                .offset(x: 230, y: 85)
            VStack(alignment: .leading, spacing: 15) {
                ForEach(Array([240.0, 380, 330, 180, 400, 290, 350, 140].enumerated()), id: \.offset) { _, w in
                    Capsule().fill(.black.opacity(0.09)).frame(width: w, height: 10)
                }
            }.offset(x: 250, y: 130)
            VistaMarea(liquido: liquido, archivio: archivio)
            Freccia().fill(.black).stroke(.white, style: .init(lineWidth: 1.6, lineJoin: .round)).frame(width: 15, height: 22)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1).offset(x: cursore.x, y: cursore.y)
        }.clipped()
    }
}

private struct Freccia: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.addLines([(0, 0), (0, 17), (4, 13.4), (6.6, 19.6), (9.4, 18.4), (6.8, 12.4), (12, 12.4)].map { CGPoint(x: $0.0, y: $0.1) })
            p.closeSubpath()
        }
    }
}

private struct Copertina: View {
    let liquido: Liquido, archivio: Archivio
    var body: some View {
        ZStack(alignment: .topLeading) {
            sfondo
            VistaMarea(liquido: liquido, archivio: archivio)
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: "Marea").font(.system(size: 58, weight: .bold))
                Text(verbatim: "Your AI limits and credits, one slide down the edge of your Mac's screen.")
                    .font(.system(size: 19, weight: .medium)).fixedSize(horizontal: false, vertical: true)
            }.foregroundStyle(.white).frame(width: 285, alignment: .leading).offset(x: 325, y: 88)
        }.clipped()
    }
}
#endif
