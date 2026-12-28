import Foundation

/// Letture remote e locali. Ogni chiave viaggia solo verso il servizio che l'ha emessa.
enum Fonti {
    static let casa = FileManager.default.homeDirectoryForCurrentUser
    static let sessione: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.httpCookieStorage = nil
        return URLSession(configuration: c)
    }()

    static func leggi(_ s: Servizio) async throws -> Lettura {
        switch s {
        case .claude: return try await ClaudeCode.limiti()
        case .creditoClaude: return try Interpreta.creditoClaude(file(".claude/credito-api/stato.json"))
        case .chatgpt: return try await Codex.limiti()
        case .ram:
            guard let l = Memoria.leggi() else { throw ErroreLettura.messaggio("Memoria non leggibile") }
            return l
        case .higgsfield: return try await Higgsfield.condiviso.lettura()
        case .elevenlabs:
            guard let d = try? file(".jarvis/elevenlabs_key"), let k = pulita(d) else { throw ErroreLettura.daCollegare }
            return try Interpreta.eleven(await scarica("https://api.elevenlabs.io/v1/user/subscription", ["xi-api-key": k]))
        case .fal, .fish:
            guard let d = Portachiavi.leggi(s.rawValue), let k = pulita(d) else { throw ErroreLettura.daCollegare }
            return try await saldo(s, chiave: k)
        }
    }

    static func saldo(_ s: Servizio, chiave: String) async throws -> Lettura {
        if s == .fal {
            return try Interpreta.fal(await scarica("https://api.fal.ai/v1/account/billing?expand=credits", ["Authorization": "Key \(chiave)"]))
        }
        return try Interpreta.fish(await scarica("https://api.fish.audio/wallet/self/api-credit", ["Authorization": "Bearer \(chiave)"]))
    }

    /// La chiave si salva solo dopo una lettura riuscita.
    static func collega(_ s: Servizio, chiave grezza: String) async throws -> Lettura {
        guard let k = pulita(Data(grezza.utf8)), k.count >= 16, k.count < 400, !k.contains(where: \.isWhitespace) else {
            throw ErroreLettura.messaggio("Negli appunti non c'è una chiave")
        }
        let l = try await saldo(s, chiave: k)
        guard Portachiavi.scrivi(s.rawValue, Data(k.utf8)) else { throw ErroreLettura.messaggio("Portachiavi non disponibile") }
        return l
    }

    private static func pulita(_ d: Data) -> String? {
        let s = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }

    private static func file(_ percorso: String) throws -> Data {
        do { return try Data(contentsOf: casa.appendingPathComponent(percorso)) }
        catch { throw ErroreLettura.messaggio("Nessun dato: apri Claude Code nel Terminale") }
    }

    static func scarica(_ url: String, _ testate: [String: String]) async throws -> Data {
        var r = URLRequest(url: URL(string: url)!)
        testate.forEach { r.setValue($1, forHTTPHeaderField: $0) }
        let (d, risposta) = try await rete(r)
        switch risposta.statusCode {
        case 200..<300: return d
        case 401: throw ErroreLettura.messaggio("Chiave non valida")
        case 403: throw ErroreLettura.permesso
        case 429: throw ErroreLettura.messaggio("Troppe richieste, riprovo più tardi")
        default: throw ErroreLettura.messaggio("Il servizio risponde \(risposta.statusCode)")
        }
    }

    static func rete(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (d, x) = try await sessione.data(for: r)
            guard let h = x as? HTTPURLResponse else { throw ErroreLettura.messaggio("Risposta non leggibile") }
            return (d, h)
        } catch let e as URLError {
            throw ErroreLettura.messaggio(e.code == .notConnectedToInternet ? "Senza connessione" : "Servizio non raggiungibile")
        }
    }
}

/// Limiti del piano Claude dal comando `/usage` della CLI ufficiale: valore dal vivo, senza consumare crediti.
/// Vale per ogni uso dell'account (Terminale, VS Code, claude.ai).
enum ClaudeCode {
    static func limiti() async throws -> Lettura {
        try await withCheckedThrowingContinuation { c in
            DispatchQueue.global(qos: .utility).async { c.resume(with: Result { try leggi() }) }
        }
    }

    private static func leggi() throws -> Lettura {
        let casa = Fonti.casa.path
        guard let bin = ["\(casa)/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
            .first(where: FileManager.default.isExecutableFile) else { throw ErroreLettura.messaggio("Claude Code non è installato") }
        let p = Process(), esce = Pipe()
        p.executableURL = URL(fileURLWithPath: bin)
        // Senza impostazioni personali: niente hook, plugin o MCP, e sempre l'abbonamento anche quando è attivo il credito API.
        p.arguments = ["-p", "/usage", "--setting-sources", "", "--strict-mcp-config", "--no-session-persistence"]
        p.environment = ["HOME": casa, "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "USER": NSUserName()]
        p.currentDirectoryURL = FileManager.default.temporaryDirectory
        p.qualityOfService = .utility
        p.standardInput = FileHandle.nullDevice; p.standardOutput = esce; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { throw ErroreLettura.messaggio("Claude Code non si avvia") }
        let guardia = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 45, execute: guardia)
        defer { guardia.cancel() }
        let d = esce.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw ErroreLettura.messaggio("Claude Code non risponde") }
        return try Interpreta.claude(String(decoding: d, as: UTF8.self))
    }
}

/// Limiti ChatGPT/Codex dal server locale della CLI ufficiale: gestisce lei il proprio accesso.
enum Codex {
    static func limiti() async throws -> Lettura {
        try await withCheckedThrowingContinuation { c in
            DispatchQueue.global(qos: .utility).async { c.resume(with: Result { try leggi() }) }
        }
    }

    private static func leggi() throws -> Lettura {
        let casa = Fonti.casa.path
        let cartelle = ["\(casa)/.npm-global/bin", "\(casa)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]
        guard let bin = cartelle.map({ $0 + "/codex" }).first(where: FileManager.default.isExecutableFile) else {
            throw ErroreLettura.messaggio("Codex non è installato")
        }
        let p = Process(), entra = Pipe(), esce = Pipe()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = ["app-server"]
        p.environment = ["HOME": casa, "PATH": cartelle.joined(separator: ":"), "USER": NSUserName()]
        p.standardInput = entra; p.standardOutput = esce; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { throw ErroreLettura.messaggio("Codex non si avvia") }
        let guardia = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: guardia)
        defer { guardia.cancel(); try? entra.fileHandleForWriting.close(); if p.isRunning { p.terminate() } }

        func invia(_ j: [String: Any]) throws {
            var d = try JSONSerialization.data(withJSONObject: j); d.append(10)
            try entra.fileHandleForWriting.write(contentsOf: d)
        }
        try invia(["id": 1, "method": "initialize", "params": ["clientInfo": ["name": "marea", "title": "Marea", "version": "1.0"]]])
        var resto = Data()
        while true {
            let pezzo = esce.fileHandleForReading.availableData
            if pezzo.isEmpty { throw ErroreLettura.messaggio("Codex non risponde") }
            resto.append(pezzo)
            while let i = resto.firstIndex(of: 10) {
                let riga = Data(resto[resto.startIndex..<i])
                resto = Data(resto[resto.index(after: i)...])
                guard let j = try? Interpreta.json(riga), let id = Interpreta.numero(j["id"]) else { continue }
                if id == 1 {
                    try invia(["method": "initialized"])
                    try invia(["id": 2, "method": "account/rateLimits/read"])
                } else if id == 2 {
                    guard let r = j["result"] as? [String: Any] else { throw ErroreLettura.messaggio("Accedi a Codex dal Terminale") }
                    return try Interpreta.codex(r)
                }
            }
        }
    }
}
