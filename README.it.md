# Marea

[English](README.md) · Italiano

Una striscia nera liquida che esce dal bordo sinistro dello schermo del Mac e mostra quanto resta dei tuoi servizi AI. Swift e SwiftUI nativi, nessuna dipendenza esterna.

## Come funziona

Fai scorrere il cursore verso il basso lungo il bordo sinistro, dal terzo alto dello schermo verso il centro. Una goccia si gonfia e si apre in un pannello stretto; quando ti allontani, rientra. Il cursore fermo sul bordo o in risalita non la apre.

Ogni riga mostra un logo e un dato. Passa sopra una riga per i dettagli; clic destro per le opzioni, compreso l'avvio all'accesso.

Servizi: Claude, ChatGPT e Codex, Higgsfield, Fal.ai, Fish Audio, ElevenLabs. In più, la RAM del Mac.

## Compilare

Servono un Mac con Apple Silicon, macOS 26, Xcode 26 e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
git clone https://github.com/alessandrobusoli98-art/marea.git
cd marea
Scripts/build.sh --installa
```

`--installa` sostituisce `/Applications/Marea.app` e la avvia. La firma predefinita è ad hoc; per usare il tuo certificato crea `Firma.local.xcconfig` con `DEVELOPMENT_TEAM` e `CODE_SIGN_IDENTITY`.

## Collegare i servizi

Claude e Codex usano le CLI a cui hai già fatto l'accesso. Per Higgsfield, Fal.ai e Fish Audio premi **Collega** nel pannello. ElevenLabs legge la chiave da `~/.jarvis/elevenlabs_key`.

## Privacy

Nessun server e nessuna telemetria. Le chiavi di Fal.ai e Fish Audio e i gettoni di Higgsfield stanno nel Portachiavi di macOS. Ogni credenziale viaggia solo verso il servizio che l'ha emessa.

## Licenza

[MIT](LICENSE). Nomi e loghi appartengono ai rispettivi proprietari. Marea è un progetto indipendente, non affiliato a questi servizi.
