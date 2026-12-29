# Marea: Claude and Codex usage limits on your Mac

English · [Italiano](README.it.md)

**See your Claude and Codex limits by sliding down the edge of your screen.**

![The panel flows out of the screen edge and shows usage for each service](docs/marea.gif)

Marea is a free AI usage monitor for macOS. It shows your Claude Code and ChatGPT/Codex usage limits, and the credits left on ElevenLabs, Fal.ai, Higgsfield and Fish Audio, in a liquid black strip that stays hidden until you call it. Native Swift and SwiftUI, no third-party dependencies.

*Animation rendered from the app's own interface, with sample data.*

## Install

Requires macOS 26 and Apple Silicon.

- **Download:** get the DMG from the [latest release](https://github.com/alessandrobusoli98-art/marea/releases/latest) and drag Marea into Applications. It is signed and notarized by Apple.
- **Homebrew:**

  ```bash
  brew tap alessandrobusoli98-art/marea https://github.com/alessandrobusoli98-art/marea
  brew trust --cask alessandrobusoli98-art/marea/marea
  brew install --cask marea
  ```

## How it works

Slide the cursor down along the left edge of the screen, from the top third towards the middle. A drop swells from the edge and opens into a narrow panel. Move away and it flows back. Resting on the edge or moving up does not open it.

Each row shows one logo and one figure. Hover over a row for the details; right-click to refresh, hide services you don't use or open Marea at login.

| Row | Shows | Source |
|---|---|---|
| Claude | Limit closest to running out (5 hours or week) | `claude -p "/usage"` from Claude Code |
| ChatGPT and Codex | Limit closest to running out | `codex app-server` from the Codex CLI |
| Higgsfield | Remaining credits | Official MCP server, browser sign-in |
| Fal.ai | Remaining balance | API key with billing permission |
| Fish Audio | Remaining balance | API key with billing permission |
| ElevenLabs | Monthly characters used | API key with user read permission |
| RAM | Memory in use, coloured by system memory pressure | macOS kernel statistics |

The interface is in English, or Italian if that is your Mac's first language.

## Build from source

Requirements: a Mac with Apple Silicon, macOS 26, Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
git clone https://github.com/alessandrobusoli98-art/marea.git
cd marea
Scripts/build.sh --installa
```

`--installa` replaces `/Applications/Marea.app` and launches it. Without it, the app stays in `build/Build/Products/Release`.

The build is signed ad hoc by default. To use your own certificate, create `Firma.local.xcconfig` with `DEVELOPMENT_TEAM` and `CODE_SIGN_IDENTITY`.

## Connect the services

Claude and Codex use the CLIs you are already signed in to. For the others, press **Connect** in the panel. You can also use the Terminal; for Fal.ai, ElevenLabs and Fish Audio, copy the key first:

```bash
/Applications/Marea.app/Contents/MacOS/Marea --collega fal   # or elevenlabs, fish, higgsfield
```

## Privacy

Marea has no server and no telemetry. API keys and the Higgsfield tokens are stored in the macOS Keychain, and each credential is sent only to the service that issued it.

## Code

- `App/Liquido.swift`: springs, liquid shape and edge gesture
- `App/Vista.swift`: SwiftUI interface
- `App/Fonti.swift`, `App/Higgsfield.swift`: data sources
- `App/Letture.swift`: response parsing
- `Tests/`: unit tests

## Contributing

The quickest way in is adding a service: [CONTRIBUTING.md](CONTRIBUTING.md) lists the places to touch. You can also [ask for one](https://github.com/alessandrobusoli98-art/marea/issues/new?template=service.yml).

## License

[MIT](LICENSE). Product names and logos belong to their owners. Marea is an independent project, not affiliated with those services.
