import AppKit
import SwiftUI

final class PannelloBordo: NSPanel {
    override var canBecomeKey: Bool { true }
    override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
}
final class Ospite: NSHostingView<VistaMarea> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class Regista: NSObject, NSApplicationDelegate {
    private let liquido = Liquido(), archivio = Archivio()
    private var pannello: PannelloBordo!
    private var battito: CADisplayLink?
    private var ultimoTempo = 0.0
    private var osservatori: [Any] = []
    private var scadenza: DispatchWorkItem?, chiusura: DispatchWorkItem?
    private var gesto = GestoBordo()
    private var menuAperto = false
    private var bordi: [NSRect] = NSScreen.screens.map(\.frame)   // interrogare NSScreen a ogni evento costa troppo
    private let lento = CommandLine.arguments.contains("--lento") ? 0.06 : 1.0
    private let dimostra = CommandLine.arguments.contains("--dimostra")

    func applicationDidFinishLaunching(_ n: Notification) {
        pannello = PannelloBordo(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        pannello.isOpaque = false
        pannello.backgroundColor = .clear
        pannello.hasShadow = false
        pannello.level = .statusBar
        pannello.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        pannello.ignoresMouseEvents = true
        pannello.acceptsMouseMovedEvents = true
        pannello.isReleasedWhenClosed = false
        pannello.animationBehavior = .none
        let vista = Ospite(rootView: VistaMarea(liquido: liquido, archivio: archivio))
        vista.sizingOptions = []
        pannello.contentView = vista

        battito = vista.displayLink(target: self, selector: #selector(passo))
        battito?.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        battito?.isPaused = true
        battito?.add(to: .main, forMode: .common)
        liquido.avvia = { [weak self] in
            guard let self, battito?.isPaused == true else { return }
            ultimoTempo = 0; battito?.isPaused = false
        }

        let eventi: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown]
        osservatori.append(NSEvent.addGlobalMonitorForEvents(matching: eventi) { [weak self] _ in
            MainActor.assumeIsolated { self?.mouse() }
        } as Any)
        osservatori.append(NSEvent.addLocalMonitorForEvents(matching: eventi) { [weak self] e in
            MainActor.assumeIsolated { self?.mouse() }; return e
        } as Any)
        let c = NotificationCenter.default
        c.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.menuAperto = true }
        }
        c.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.menuAperto = false; self?.mouse() }
        }
        c.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.bordi = NSScreen.screens.map(\.frame); self?.chiudi() }
        }

        archivio.aggiorna()
        let t = Timer(timeInterval: 600, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.archivio.aggiorna() } }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)

        if dimostra {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [self] in
                posiziona(NSScreen.main!.frame); mostra(); liquido.vai(.aperto, cursore: liquido.altezzaSchermo / 2)
            }
        }
    }

    @objc private func passo(_ b: CADisplayLink) {
        let dt = ultimoTempo == 0 ? 1.0 / 120 : b.targetTimestamp - ultimoTempo
        ultimoTempo = b.targetTimestamp
        liquido.avanza(dt * lento)
        // In chiusura basta che la goccia sia rientrata: le altre molle non si vedono più.
        let rientrata = liquido.fase == .chiuso && liquido.w.valore < 0.5
        guard liquido.ferma || rientrata else { return }
        b.isPaused = true
        if rientrata { liquido.azzera(); pannello.orderOut(nil) }
    }

    private func posiziona(_ s: NSRect) {
        let r = NSRect(x: s.minX, y: s.minY, width: Liquido.larghezzaPannello + 330, height: s.height)
        if pannello.frame != r { pannello.setFrame(r, display: false) }
        liquido.altezzaSchermo = r.height
    }

    private func mostra() {
        liquido.riduciMovimento = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !pannello.isVisible { pannello.orderFrontRegardless() }
    }

    private func mouse() {
        guard !dimostra, !menuAperto else { return }
        let m = NSEvent.mouseLocation
        if liquido.fase != .aperto {
            // Si parte toccando il bordo; poi la mano può scostarsi un po' senza perdere il gesto.
            let fascia = gesto.attivo ? 28.0 : 3.0
            guard let s = bordi.first(where: { m.x >= $0.minX && m.x < $0.minX + fascia && m.y >= $0.minY && m.y <= $0.maxY }),
                  NSEvent.pressedMouseButtons == 0 else {
                gesto.annulla()
                if liquido.fase == .goccia { chiudi() }
                return
            }
            let y = s.maxY - m.y
            let avanzamento = gesto.muovi(y: y, tempo: ProcessInfo.processInfo.systemUptime, altezza: s.height)
            if avanzamento >= 1 {
                gesto.annulla(); scadenza?.cancel()
                posiziona(s); mostra(); apri(s.height / 2)
            } else if avanzamento > 0.25 {
                posiziona(s); mostra()
                liquido.vai(.goccia, cursore: s.height / 2, crescita: avanzamento)
                scadenza?.cancel()
                let d = DispatchWorkItem { [weak self] in
                    guard let self, liquido.fase == .goccia else { return }
                    gesto.annulla(); chiudi()
                }
                scadenza = d
                DispatchQueue.main.asyncAfter(deadline: .now() + GestoBordo.pausaMassima, execute: d)
            } else if liquido.fase == .goccia { chiudi() }
            return
        }
        let p = CGPoint(x: m.x - pannello.frame.minX, y: pannello.frame.maxY - m.y)
        pannello.ignoresMouseEvents = !liquido.contiene(p)
        // Lungo il bordo c'è più tolleranza: una discesa veloce supera facilmente il pannello.
        if p.x >= 0, liquido.contiene(p, margine: p.x < 28 ? 170 : 22) {
            chiusura?.cancel(); chiusura = nil
        } else if chiusura == nil {
            let c = DispatchWorkItem { [weak self] in self?.chiusura = nil; if self?.menuAperto == false { self?.chiudi() } }
            chiusura = c
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: c)
        }
    }

    private func apri(_ y: Double) {
        liquido.vai(.aperto, cursore: y)
        archivio.aggiorna(minimo: 120)
        mouse()
    }

    private func chiudi() {
        pannello.ignoresMouseEvents = true
        liquido.vai(.chiuso)
    }
}

/// Collegamento da Terminale: `Marea --collega fal|fish|elevenlabs` (chiave dagli appunti) o `--collega higgsfield`.
/// Stampa solo l'esito, mai la chiave.
let argomenti = CommandLine.arguments
if let i = argomenti.firstIndex(of: "--collega"), i + 1 < argomenti.count, let s = Servizio(rawValue: argomenti[i + 1]) {
    Task {
        do {
            let l: Lettura
            if s == .higgsfield {
                try await Higgsfield.condiviso.accedi()
                l = try await Higgsfield.condiviso.lettura()
            } else {
                l = try await Fonti.collega(s, chiave: NSPasteboard.general.string(forType: .string) ?? "")
                NSPasteboard.general.clearContents()
            }
            print(T("collegato:", "connected:"), l.valore ?? "", l.unita ?? "", l.nota ?? "")
            exit(0)
        } catch { print(T("non collegato:", "not connected:"), error.localizedDescription); exit(1) }
    }
    RunLoop.main.run()
}

#if DEBUG
if let i = argomenti.firstIndex(of: "--anteprima"), i + 1 < argomenti.count {
    let cartella = URL(fileURLWithPath: argomenti[i + 1])
    MainActor.assumeIsolated { do { try Anteprima.genera(in: cartella) } catch { print(error) } }
    exit(0)
}
#endif

let app = NSApplication.shared
let regista = MainActor.assumeIsolated { Regista() }
app.delegate = regista
app.setActivationPolicy(.accessory)
app.run()
