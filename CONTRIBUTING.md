# Contributing

Issues and pull requests are welcome in English or Italian.

## Set up

You need a Mac with Apple Silicon, macOS 26, Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
Scripts/build.sh              # builds the app into build/
xcodebuild -project Marea.xcodeproj -scheme Marea -destination "platform=macOS,arch=arm64" test
```

`Marea.xcodeproj` is generated from `project.yml`, so it is not in the repository.

## Add a service

The code is in Italian; these are the places to touch:

1. `App/Letture.swift`: add a case to `Servizio`, its name, and a parser in `Interpreta` that turns the response into a `Lettura`.
2. `App/Fonti.swift`: fetch the data in `leggi`.
3. `App/Assets.xcassets`: an SVG in `logo-<case name>.imageset`. If the service needs a key, also update `collegabile`, `collegati` and `paginaChiavi` in `App/Vista.swift`.
4. `Tests/Prove.swift`: a test for the parser, using a sample response with no personal data.

Prefer an official API or CLI. Keys go in the Keychain and are sent only to the service that issued them.

## Pull requests

- Keep each one to a single change.
- Write interface text in both languages with `T("italiano", "English")`.
- Marea has no third-party dependencies and no telemetry. Please keep it that way.
- Never include keys, tokens or real account data in issues, tests or screenshots.
