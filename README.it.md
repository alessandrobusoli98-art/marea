# Marea: limiti di Claude e Codex sul tuo Mac

[English](README.md) · Italiano

![Il pannello esce dal bordo dello schermo e mostra i consumi](docs/marea.gif)

Una striscia nera liquida che esce dal bordo sinistro dello schermo del Mac e mostra quanto resta dei tuoi servizi AI. Swift e SwiftUI nativi, nessuna dipendenza esterna.

*Animazione prodotta dall'interfaccia dell'app, con dati di esempio.*

## Installare

Servono macOS 26 e Apple Silicon. Scarica il DMG dall'[ultima versione](https://github.com/alessandrobusoli98-art/marea/releases/latest), firmato e autenticato da Apple, oppure usa Homebrew:

```bash
brew tap alessandrobusoli98-art/marea https://github.com/alessandrobusoli98-art/marea
brew trust --cask alessandrobusoli98-art/marea/marea
brew install --cask marea
```

## Come funziona

Fai scorrere il cursore verso il basso lungo il bordo sinistro, dal terzo alto dello schermo verso il centro. Una goccia si gonfia e si apre in un pannello stretto; quando ti allontani, rientra. Il cursore fermo sul bordo o in risalita non la apre.

Ogni riga mostra un logo e un dato. Passa sopra una riga per i dettagli; clic destro per le opzioni, comprese quelle per nascondere i servizi che non usi e avviare Marea all'accesso.

Servizi: Claude, ChatGPT e Codex, Higgsfield, Fal.ai, Fish Audio, ElevenLabs. In più, la RAM del Mac.

## Compilare dal codice

Servono un Mac con Apple Silicon, macOS 26, Xcode 26 e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
git clone https://github.com/alessandrobusoli98-art/marea.git
cd marea
Scripts/build.sh --installa
```

`--installa` sostituisce `/Applications/Marea.app` e la avvia. La firma predefinita è ad hoc; per usare il tuo certificato crea `Firma.local.xcconfig` con `DEVELOPMENT_TEAM` e `CODE_SIGN_IDENTITY`.

## Collegare i servizi

Claude e Codex usano le CLI a cui hai già fatto l'accesso. Per gli altri premi **Collega** nel pannello.

## Privacy

Nessun server e nessuna telemetria. Le chiavi API e i gettoni di Higgsfield stanno nel Portachiavi di macOS. Ogni credenziale viaggia solo verso il servizio che l'ha emessa.

## Licenza

[MIT](LICENSE). Nomi e loghi appartengono ai rispettivi proprietari. Marea è un progetto indipendente, non affiliato a questi servizi.
