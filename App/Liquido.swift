import SwiftUI

/// Molla smorzata integrata a passi fissi: si può cambiare bersaglio in qualsiasi momento senza scatti.
struct Molla {
    var valore: Double
    var velocita = 0.0
    var bersaglio: Double
    var rigidita: Double
    var smorzamento: Double   // 1 = nessun rimbalzo

    init(_ v: Double, rigidita: Double, smorzamento: Double) {
        valore = v; bersaglio = v
        self.rigidita = rigidita; self.smorzamento = smorzamento
    }

    mutating func avanza(_ dt: Double) {
        let c = 2 * smorzamento * rigidita.squareRoot()
        var resto = min(dt, 1.0 / 20)
        while resto > 0 {
            let h = min(resto, 1.0 / 480)
            velocita += (rigidita * (bersaglio - valore) - c * velocita) * h
            valore += velocita * h
            resto -= h
        }
        if ferma { valore = bersaglio; velocita = 0 }
    }

    var ferma: Bool { abs(bersaglio - valore) < 0.05 && abs(velocita) < 0.5 }
}

/// Goccia attaccata al bordo sinistro. Da piccola è un rigonfiamento, da grande un pannello
/// con due raccordi concavi verso il bordo, come acqua trattenuta dalla tensione superficiale.
struct FormaLiquida: Shape {
    var larghezza: Double
    var mezzaAltezza: Double
    var centro: Double
    var spinta: Double        // pancia del lato destro, proporzionale alla velocità

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = max(larghezza, 0), h = max(mezzaAltezza, 1)
        guard w > 0.5 else { return p }
        let f = min(w * 0.5, 26)                 // raccordo concavo
        let r = min(w - f, 34, h)                // angolo convesso
        let k = 0.5523
        let su = centro - h, giu = centro + h
        let x0 = -12.0                           // oltre lo schermo: nasconde il bordo del vetro

        p.move(to: CGPoint(x: x0, y: su - f))
        p.addLine(to: CGPoint(x: 0, y: su - f))
        p.addCurve(to: CGPoint(x: f, y: su),
                   control1: CGPoint(x: 0, y: su - f * (1 - k)), control2: CGPoint(x: f * (1 - k), y: su))
        p.addLine(to: CGPoint(x: w - r, y: su))
        p.addCurve(to: CGPoint(x: w, y: su + r),
                   control1: CGPoint(x: w - r * (1 - k), y: su), control2: CGPoint(x: w, y: su + r * (1 - k)))
        let tratto = giu - su - 2 * r
        let pancia = min(max(spinta, -w * 0.3), 28, tratto * 0.12)   // proporzionata al tratto: niente punte
        p.addCurve(to: CGPoint(x: w, y: giu - r),
                   control1: CGPoint(x: w + pancia, y: su + r + tratto * 0.3),
                   control2: CGPoint(x: w + pancia, y: giu - r - tratto * 0.3))
        p.addCurve(to: CGPoint(x: w - r, y: giu),
                   control1: CGPoint(x: w, y: giu - r * (1 - k)), control2: CGPoint(x: w - r * (1 - k), y: giu))
        p.addLine(to: CGPoint(x: f, y: giu))
        p.addCurve(to: CGPoint(x: 0, y: giu + f),
                   control1: CGPoint(x: f * (1 - k), y: giu), control2: CGPoint(x: 0, y: giu + f * (1 - k)))
        p.addLine(to: CGPoint(x: x0, y: giu + f))
        p.closeSubpath()
        return p
    }
}

/// Riconosce la discesa lungo il bordo: parte dal terzo alto dello schermo e si compie arrivando verso il centro.
struct GestoBordo {
    static let partenza = 0.33, arrivo = 0.45, pausaMassima = 0.6, risalita = 6.0
    private var inizio: Double?, piuBasso = 0.0, ultimo = 0.0

    /// Avanzamento del gesto da 0 a 1; `y` cresce verso il basso.
    mutating func muovi(y: Double, tempo: Double, altezza: Double) -> Double {
        guard let i = inizio, tempo - ultimo <= Self.pausaMassima, y >= piuBasso - Self.risalita else {
            inizio = y; piuBasso = y; ultimo = tempo
            return 0
        }
        // Solo la discesa tiene vivo il gesto: un cursore fermo che trema scade.
        if y > piuBasso { piuBasso = y; ultimo = tempo }
        guard i <= altezza * Self.partenza else { return 0 }
        return min((piuBasso - i) / (altezza * Self.arrivo - i), 1)
    }
    var attivo: Bool { inizio != nil }
    mutating func annulla() { inizio = nil }
}

@MainActor @Observable
final class Liquido {
    enum Fase { case chiuso, goccia, aperto }

    static let larghezzaPannello = 124.0

    private(set) var fase = Fase.chiuso
    private(set) var w = Molla(0, rigidita: 260, smorzamento: 0.66)
    private(set) var h = Molla(22, rigidita: 170, smorzamento: 0.74)
    private(set) var y = Molla(400, rigidita: 210, smorzamento: 0.9)
    @ObservationIgnored var altezzaContenuto = 216.0 { didSet { if fase == .aperto { aggiornaBersagli() } } }
    @ObservationIgnored var altezzaSchermo = 900.0
    @ObservationIgnored var riduciMovimento = false
    @ObservationIgnored var avvia: () -> Void = {}
    @ObservationIgnored private var cursore = 400.0
    @ObservationIgnored private var crescita = 1.0

    var forma: FormaLiquida {
        FormaLiquida(larghezza: w.valore, mezzaAltezza: h.valore, centro: y.valore,
                     spinta: riduciMovimento ? 0 : w.velocita * 0.014)
    }
    var ferma: Bool { w.ferma && h.ferma && y.ferma }

    /// `crescita` (0…1) gonfia la goccia mentre il gesto avanza.
    func vai(_ nuova: Fase, cursore c: Double? = nil, crescita g: Double = 1) {
        if let c { cursore = c }
        crescita = g
        // Da fermo la goccia nasce sotto il cursore, senza scivolare dalla posizione precedente.
        if fase == .chiuso, nuova != .chiuso, w.valore < 1 {
            y.valore = cursore; y.velocita = 0; h.valore = 16; h.velocita = 0
        }
        fase = nuova
        aggiornaBersagli()
    }

    private func aggiornaBersagli() {
        switch fase {
        case .chiuso:
            w.bersaglio = 0; h.bersaglio = 22
            w.rigidita = 230; w.smorzamento = 0.95
        case .goccia:
            w.bersaglio = 8 + 30 * crescita; h.bersaglio = 18 + 26 * crescita; y.bersaglio = cursore
            w.rigidita = 420; w.smorzamento = 0.6
        case .aperto:
            w.bersaglio = Self.larghezzaPannello; h.bersaglio = altezzaContenuto / 2
            w.rigidita = 260; w.smorzamento = 0.66
            let margine = altezzaContenuto / 2 + 44
            y.bersaglio = margine * 2 > altezzaSchermo ? altezzaSchermo / 2
                : min(max(cursore, margine), altezzaSchermo - margine)
        }
        if riduciMovimento {
            for k in [\Liquido.w, \Liquido.h, \Liquido.y] as [ReferenceWritableKeyPath<Liquido, Molla>] {
                self[keyPath: k].valore = self[keyPath: k].bersaglio
                self[keyPath: k].velocita = 0
            }
        }
        avvia()
    }

    func azzera() {
        w.valore = 0; w.velocita = 0
        h.valore = h.bersaglio; h.velocita = 0
        y.valore = y.bersaglio; y.velocita = 0
    }

    func avanza(_ dt: Double) { w.avanza(dt); h.avanza(dt); y.avanza(dt) }

    /// Area che tiene aperto il pannello, in coordinate con origine in alto a sinistra.
    func contiene(_ p: CGPoint, margine: Double = 0) -> Bool {
        p.x <= w.bersaglio + margine
            && abs(p.y - y.bersaglio) <= h.bersaglio + margine
    }
}
