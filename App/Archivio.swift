import SwiftUI

@MainActor @Observable
final class Archivio {
    struct Voce { var lettura: Lettura?; var errore: ErroreLettura?; var occupato = false; var quando: Date? }
    private(set) var voci: [Servizio: Voce] = [:]
    private(set) var ultimo: Date?
    var aggiornando: Bool { voci.values.contains { $0.occupato } }

    private(set) var evidenza: Servizio?

    /// Il credito di riserva compare solo quando lo si sta davvero consumando.
    var servizi: [Servizio] { Servizio.allCases.filter { $0 != .creditoClaude || voce($0).lettura?.valore == "In uso" } }

    func evidenzia(_ s: Servizio, _ dentro: Bool) {
        if dentro { evidenza = s } else if evidenza == s { evidenza = nil }
    }

    func dettaglio(_ s: Servizio) -> [String] {
        let v = voce(s)
        var r = [s.nome]
        if let l = v.lettura {
            if let x = l.valore { r.append([x, l.unita].compactMap { $0 }.joined(separator: " ")) }
            r += l.finestre.map { f in
                "\(f.nome): \(Formati.percento(f.usato))" + (f.azzeramento.map { ", si azzera \(Formati.momento($0))" } ?? "")
            }
            if let n = l.nota { r.append(n) }
        } else if v.occupato { r.append(s == .higgsfield && v.quando != nil ? "Completa l'accesso nel browser" : "Lettura in corso") }
        if let e = v.errore, !(v.lettura == nil && v.occupato) { r.append(e.localizedDescription) }
        return r
    }

    func voce(_ s: Servizio) -> Voce { voci[s] ?? Voce() }

    func aggiorna(minimo: TimeInterval = 0) {
        for s in Servizio.allCases {
            let v = voce(s)
            let locale = s == .creditoClaude || s == .ram
            if v.occupato || (!locale && v.quando.map { Date.now.timeIntervalSince($0) < minimo } == true) { continue }
            esegui(s) { try await Fonti.leggi(s) }
        }
    }

    /// Lettura dal vivo, finché il pannello resta aperto: da chiuso non deve costare nulla.
    func seguiRam() async {
        while !Task.isCancelled {
            if let l = Memoria.leggi(), l != voce(.ram).lettura {
                withAnimation(.smooth(duration: 0.3)) { voci[.ram] = Voce(lettura: l, quando: .now) }
            }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    func collega(_ s: Servizio, chiave: String) { esegui(s) { try await Fonti.collega(s, chiave: chiave) } }

    func accediHiggsfield() {
        esegui(.higgsfield) {
            try await Higgsfield.condiviso.accedi()
            return try await Higgsfield.condiviso.lettura()
        }
    }

    func scollega(_ s: Servizio) { Portachiavi.togli(s.rawValue); voci[s] = Voce(errore: .daCollegare) }

    private func esegui(_ s: Servizio, _ lavoro: @escaping () async throws -> Lettura) {
        guard !voce(s).occupato else { return }
        voci[s, default: Voce()].occupato = true
        Task {
            var v = voce(s)
            do { v.lettura = try await lavoro(); v.errore = nil }
            catch let e as ErroreLettura { v.errore = e; if e == .daCollegare { v.lettura = nil } }
            catch { v.errore = .messaggio("Lettura non riuscita") }
            v.occupato = false; v.quando = .now
            withAnimation(.smooth(duration: 0.45)) { voci[s] = v; ultimo = .now }
        }
    }
}
