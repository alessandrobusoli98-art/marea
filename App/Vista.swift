import ServiceManagement
import SwiftUI

struct VistaMarea: View {
    let liquido: Liquido
    let archivio: Archivio

    var body: some View {
        let forma = liquido.forma
        ZStack(alignment: .topLeading) {
            Color.clear
            if forma.larghezza > 0.5 {
                NeroLiquido(forma: forma)
                Contenuto(archivio: archivio, liquido: liquido)
                    .frame(width: Liquido.larghezzaPannello)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { liquido.altezzaContenuto = $0 }
                    // Il contenuto segue il fronte dell'onda: entra insieme al bordo destro.
                    .offset(x: min(forma.larghezza - Liquido.larghezzaPannello, 0) * 0.35,
                            y: forma.centro - liquido.altezzaContenuto / 2)
                    .mask { forma }
                    .allowsHitTesting(liquido.fase == .aperto)
                    .accessibilityHidden(liquido.fase != .aperto)
                if liquido.fase == .aperto, let s = archivio.evidenza, let i = archivio.servizi.firstIndex(of: s) {
                    Etichetta(righe: archivio.dettaglio(s))
                        .fixedSize()
                        .frame(height: 0)   // centrata sulla riga
                        .offset(x: Liquido.larghezzaPannello + 8,
                                y: liquido.y.bersaglio - liquido.altezzaContenuto / 2 + Riga.margine + (Double(i) + 0.5) * Riga.altezza)
                        .transition(.opacity.animation(.easeOut(duration: 0.14)))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}

/// Nero lucido: vetro di sistema quasi pieno, con un riflesso interno che dà volume al bordo.
private struct NeroLiquido: View {
    let forma: FormaLiquida
    var body: some View {
        ZStack {
            Color.clear.glassEffect(.regular, in: forma)
            forma.fill(.black.opacity(0.88))
            forma.stroke(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.08), .white.opacity(0.26)],
                                        startPoint: .top, endPoint: .bottom), lineWidth: 5)
                .blur(radius: 5)
                .mask { forma }
            forma.stroke(.white.opacity(0.16), lineWidth: 0.75)
        }
    }
}

private struct Contenuto: View {
    let archivio: Archivio
    let liquido: Liquido
    @Environment(\.accessibilityReduceMotion) private var fermo

    var body: some View {
        let aperto = liquido.fase == .aperto
        VStack(spacing: 0) {
            ForEach(Array(archivio.servizi.enumerated()), id: \.element) { i, s in
                Riga(servizio: s, voce: archivio.voce(s), archivio: archivio)
                    .modifier(Emersione(aperto: aperto, posto: i, fermo: fermo))
            }
        }
        .padding(.leading, 14).padding(.trailing, 16).padding(.vertical, Riga.margine)
        .contentShape(.rect)
        .contextMenu { Opzioni(archivio: archivio) }
        .task(id: aperto) { if aperto { await archivio.seguiRam() } }
    }
}

/// Le righe affiorano in sequenza e si ritirano tutte insieme.
private struct Emersione: ViewModifier {
    let aperto: Bool, posto: Int, fermo: Bool
    func body(content: Content) -> some View {
        content
            .opacity(aperto ? 1 : 0)
            .blur(radius: aperto || fermo ? 0 : 6)
            .offset(x: aperto || fermo ? 0 : -18)
            .animation(aperto ? .spring(duration: 0.42, bounce: 0.18).delay(fermo ? 0 : 0.07 + Double(posto) * 0.028)
                              : .easeOut(duration: 0.12), value: aperto)
    }
}

private struct Opzioni: View {
    let archivio: Archivio
    var body: some View {
        Button(T("Aggiorna", "Refresh")) { archivio.aggiorna() }
        Toggle(T("Apri all'accesso", "Open at login"), isOn: Binding(
            get: { SMAppService.mainApp.status == .enabled },
            set: { si in
                do { if si { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                catch { NSSound.beep() }
            }))
        Menu(T("Servizi", "Services")) {
            ForEach(Servizio.allCases.filter { $0 != .creditoClaude }) { s in
                Toggle(s.nome, isOn: Binding(get: { !archivio.nascosti.contains(s) }, set: { archivio.mostra(s, $0) }))
                    .disabled(archivio.servizi == [s])   // almeno una riga: il menu si apre da lì
            }
        }
        let collegati = [Servizio.higgsfield, .fal, .elevenlabs, .fish].filter { archivio.voce($0).lettura != nil }
        if !collegati.isEmpty {
            Menu(T("Scollega", "Disconnect")) { ForEach(collegati) { s in Button(s.nome) { archivio.scollega(s) } } }
        }
        Divider()
        Button(T("Esci da Marea", "Quit Marea")) { NSApp.terminate(nil) }
    }
}

/// Un logo, un dato. Il dettaglio completo sta nel tooltip e in VoiceOver.
struct Riga: View {
    let servizio: Servizio
    let voce: Archivio.Voce
    let archivio: Archivio
    static let altezza = 32.0, margine = 12.0

    var body: some View {
        HStack(spacing: 10) {
            (servizio == .ram ? Image(systemName: "memorychip") : Image("logo-\(servizio.rawValue)"))
                .resizable().scaledToFit().frame(width: 18, height: 18)
                .scaleEffect(servizio == .fish ? 1.35 : 1)   // il marchio è molto basso nel suo riquadro
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            dato
        }
        .frame(height: Self.altezza)
        .contentShape(.rect)
        .onHover { archivio.evidenzia(servizio, $0) }
        .accessibilityElement(children: voce.lettura == nil ? .contain : .ignore)
        .accessibilityLabel(archivio.dettaglio(servizio).joined(separator: ", "))
    }

    @ViewBuilder private var dato: some View {
        if let l = voce.lettura {
            Text(l.sintesi)
                .font(.system(size: 14, weight: .semibold)).monospacedDigit()
                .foregroundStyle(l.gravita == .critica ? Color.red : l.gravita == .attenzione ? .orange : .white)
                .lineLimit(1).minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .opacity(voce.errore == nil ? 1 : 0.55)
        } else if voce.occupato {
            ProgressView().controlSize(.mini)
        } else if voce.errore == .daCollegare || voce.errore == .permesso || collegabile {
            if servizio == .higgsfield {
                Button(T("Collega", "Connect")) { archivio.accediHiggsfield() }.buttonStyle(Pastiglia()).fixedSize()
            } else if collegabile {
                Menu(T("Collega", "Connect")) {
                    Button(T("1. Crea una chiave \(servizio.nome) con permesso", "1. Create a \(servizio.nome) key with permission:") + (servizio == .elevenlabs ? " User" : " Billing")) {
                        NSWorkspace.shared.open(paginaChiavi)
                    }
                    Button(T("2. Incolla la chiave copiata", "2. Paste the copied key")) {
                        archivio.collega(servizio, chiave: NSPasteboard.general.string(forType: .string) ?? "")
                    }
                }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(Pastiglia()).fixedSize()
            } else { assente }
        } else { assente }
    }

    private var paginaChiavi: URL {
        let indirizzo = switch servizio {
        case .fal: "https://fal.ai/dashboard/keys"
        case .elevenlabs: "https://elevenlabs.io/app/settings/api-keys"
        default: "https://fish.audio/app/api-keys/"
        }
        return URL(string: indirizzo)!
    }
    private var collegabile: Bool { [.higgsfield, .fal, .elevenlabs, .fish].contains(servizio) }
    private var assente: some View { Text(T("n.d.", "n/a")).font(.system(size: 13)).foregroundStyle(.white.opacity(0.65)) }
}

/// Dettaglio della riga sotto il cursore. I tooltip di sistema non compaiono in un pannello senza focus.
private struct Etichetta: View {
    let righe: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(righe.enumerated()), id: \.offset) { i, r in
                Text(r).font(.system(size: 11, weight: i == 0 ? .semibold : .regular))
                    .foregroundStyle(.white.opacity(i == 0 ? 1 : 0.78)).monospacedDigit()
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 8)
        .background(.black.opacity(0.9), in: .rect(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(.white.opacity(0.16), lineWidth: 0.75) }
    }
}

/// I pulsanti di sistema si spengono nelle finestre senza focus, e questo pannello non lo prende mai.
private struct Pastiglia: ButtonStyle {
    @State private var sopra = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium)).foregroundStyle(.white)
            .padding(.horizontal, 9).frame(height: 22)
            .background(.white.opacity(configuration.isPressed ? 0.28 : sopra ? 0.21 : 0.14), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .contentShape(.capsule)
            .onHover { sopra = $0 }
            .animation(.easeOut(duration: 0.15), value: sopra)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
