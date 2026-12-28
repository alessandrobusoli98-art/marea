# Marea

English · [Italiano](README.it.md)

A liquid black strip that flows out of the left edge of your Mac's screen and shows how much of your AI services you have left. Native Swift and SwiftUI, no third-party dependencies.

## How it works

Slide the cursor down along the left edge of the screen, from the top third towards the middle. A drop swells from the edge and opens into a narrow panel. Move away and it flows back. Resting on the edge or moving up does not open it.

Each row shows one logo and one figure. Hover over a row for the details; right-click for the options, including launch at login.

| Row | Shows | Source |
|---|---|---|
| Claude | Limit closest to running out (5 hours or week) | `claude -p "/usage"` from Claude Code |
| ChatGPT and Codex | Limit closest to running out | `codex app-server` from the Codex CLI |
| Higgsfield | Remaining credits | Official MCP server, browser sign-in |
| Fal.ai | Remaining balance | API key with billing permission |
| Fish Audio | Remaining balance | API key with billing permission |
| ElevenLabs | Monthly characters used | API key in `~/.jarvis/elevenlabs_key` |
| RAM | Memory in use, coloured by system memory pressure | macOS kernel statistics |

The interface is in Italian.

## Build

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

Claude and Codex use the CLIs you are already signed in to. For Higgsfield, Fal.ai and Fish Audio, press **Collega** in the panel. You can also use the Terminal; for Fal.ai and Fish Audio, copy the key first:

```bash
/Applications/Marea.app/Contents/MacOS/Marea --collega fal   # or fish, higgsfield
```

## Privacy

Marea has no server and no telemetry. Fal.ai and Fish Audio keys and the Higgsfield tokens are stored in the macOS Keychain, and each credential is sent only to the service that issued it.

## Code

- `App/Liquido.swift`: springs, liquid shape and edge gesture
- `App/Vista.swift`: SwiftUI interface
- `App/Fonti.swift`, `App/Higgsfield.swift`: data sources
- `App/Letture.swift`: response parsing
- `Tests/`: unit tests

## License

[MIT](LICENSE). Product names and logos belong to their owners. Marea is an independent project, not affiliated with those services.
