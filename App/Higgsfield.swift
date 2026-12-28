import AppKit
import CryptoKit
import Network

/// Saldo Higgsfield dal server MCP ufficiale, con accesso OAuth (PKCE) proprio di Marea.
actor Higgsfield {
    static let condiviso = Higgsfield()
    private static let mcp = URL(string: "https://mcp.higgsfield.ai/mcp")!
    private static let oauth = "https://mcp.higgsfield.ai/oauth2"
    private static let conto = "higgsfield"

    private struct Gettoni: Codable { var cliente: String; var accesso: String; var rinnovo: String?; var scade: Date }

    // MARK: Lettura

    func lettura() async throws -> Lettura {
        var g = try gettoni()
        if g.scade < .now.addingTimeInterval(60) { g = try await rinnova(g) }
        do { return try await leggi(g) }
        catch ErroreLettura.daCollegare { return try await leggi(rinnova(g)) }
    }

    private func leggi(_ g: Gettoni) async throws -> Lettura {
        var sessione: String?
        _ = try await chiama(g, &sessione, id: 1, "initialize",
                             ["protocolVersion": "2025-06-18", "capabilities": [:], "clientInfo": ["name": "marea", "version": "1.0"]])
        _ = try? await chiama(g, &sessione, id: nil, "notifications/initialized", [:])
        let saldo = try Interpreta.contenutoStrumento(
            await chiama(g, &sessione, id: 2, "tools/call", ["name": "balance", "arguments": [:]]))

        // Consumo degli ultimi 30 giorni: se una pagina manca si mostra solo il saldo.
        var spesi: Double? = 0
        var cursore: Any?
        let da = Date.now.addingTimeInterval(-30 * 86400)
        for giro in 0..<20 {
            var a: [String: Any] = ["size": 100]
            if let cursore { a["cursor"] = cursore }
            guard let r = try? await chiama(g, &sessione, id: 3 + giro, "tools/call", ["name": "transactions", "arguments": a]),
                  let j = try? Interpreta.contenutoStrumento(r), let voci = j["items"] as? [[String: Any]] else { spesi = nil; break }
            let s = Interpreta.spesa(voci, da: da)
            spesi! += s.spesi
            guard s.continua, let n = Interpreta.numero(j["next_cursor"]) else { break }
            if giro == 19 { spesi = nil } else { cursore = Int(n) }
        }
        return try Interpreta.higgsfield(saldo: saldo, spesi: spesi)
    }

    private func chiama(_ g: Gettoni, _ sessione: inout String?, id: Int?, _ metodo: String, _ parametri: [String: Any]) async throws -> [String: Any] {
        var r = URLRequest(url: Self.mcp)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        r.setValue("2025-06-18", forHTTPHeaderField: "MCP-Protocol-Version")
        r.setValue("Bearer \(g.accesso)", forHTTPHeaderField: "Authorization")
        if let sessione { r.setValue(sessione, forHTTPHeaderField: "Mcp-Session-Id") }
        var corpo: [String: Any] = ["jsonrpc": "2.0", "method": metodo, "params": parametri]
        if let id { corpo["id"] = id }
        r.httpBody = try JSONSerialization.data(withJSONObject: corpo)
        let (d, h) = try await Fonti.rete(r)
        if h.statusCode == 401 { throw ErroreLettura.daCollegare }
        guard (200..<300).contains(h.statusCode) else { throw ErroreLettura.messaggio(T("Higgsfield risponde", "Higgsfield returned") + " \(h.statusCode)") }
        if let s = h.value(forHTTPHeaderField: "Mcp-Session-Id") { sessione = s }
        guard let id else { return [:] }
        return try Interpreta.mcp(d, id: id)
    }

    // MARK: Gettoni

    private func gettoni() throws -> Gettoni {
        guard let d = Portachiavi.leggi(Self.conto), let g = try? JSONDecoder().decode(Gettoni.self, from: d) else { throw ErroreLettura.daCollegare }
        return g
    }

    private func rinnova(_ g: Gettoni) async throws -> Gettoni {
        guard let r = g.rinnovo else { throw ErroreLettura.daCollegare }
        return try await richiedi(["grant_type": "refresh_token", "refresh_token": r, "client_id": g.cliente], cliente: g.cliente, vecchio: r)
    }

    private func richiedi(_ campi: [String: String], cliente: String, vecchio: String? = nil) async throws -> Gettoni {
        var r = URLRequest(url: URL(string: Self.oauth + "/token")!)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data(Self.modulo(campi).utf8)
        let (d, h) = try await Fonti.rete(r)
        // 4xx: accesso revocato o scaduto. 5xx: problema loro, l'accesso resta valido.
        if (400..<500).contains(h.statusCode), h.statusCode != 429 { throw ErroreLettura.daCollegare }
        guard h.statusCode == 200 else { throw ErroreLettura.messaggio(T("Higgsfield risponde", "Higgsfield returned") + " \(h.statusCode)") }
        let j = try Interpreta.json(d)
        guard let a = j["access_token"] as? String else { throw ErroreLettura.messaggio(T("Accesso non riuscito", "Sign-in failed")) }
        let g = Gettoni(cliente: cliente, accesso: a, rinnovo: j["refresh_token"] as? String ?? vecchio,
                        scade: .now.addingTimeInterval(Interpreta.numero(j["expires_in"]) ?? 3600))
        guard Portachiavi.scrivi(Self.conto, try JSONEncoder().encode(g)) else { throw ErroreLettura.messaggio(T("Portachiavi non disponibile", "Keychain unavailable")) }
        return g
    }

    static func modulo(_ c: [String: String]) -> String {
        let ok = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return c.map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: ok)!)" }.joined(separator: "&")
    }

    // MARK: Accesso

    func accedi() async throws {
        let ascolto = try Ritorno()
        defer { ascolto.chiudi() }
        let porta = try await ascolto.pronto()
        let ritorno = "http://127.0.0.1:\(porta)/callback"

        var r = URLRequest(url: URL(string: Self.oauth + "/register")!)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: [
            "client_name": "Marea", "redirect_uris": [ritorno], "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"], "token_endpoint_auth_method": "none", "scope": "openid email offline_access"])
        let (d, h) = try await Fonti.rete(r)
        guard (200..<300).contains(h.statusCode), let cliente = try Interpreta.json(d)["client_id"] as? String else {
            throw ErroreLettura.messaggio(T("Higgsfield non accetta l'accesso ora", "Higgsfield is not accepting sign-ins right now"))
        }
        let verifica = Self.casuale(), stato = Self.casuale()
        let sfida = Self.b64(Data(SHA256.hash(data: Data(verifica.utf8))))
        let url = URL(string: Self.oauth + "/authorize?" + Self.modulo([
            "response_type": "code", "client_id": cliente, "redirect_uri": ritorno, "scope": "openid email offline_access",
            "state": stato, "code_challenge": sfida, "code_challenge_method": "S256", "resource": Self.mcp.absoluteString]))!
        await MainActor.run { _ = NSWorkspace.shared.open(url) }
        let codice = try await ascolto.codice(stato: stato)
        _ = try await richiedi(["grant_type": "authorization_code", "code": codice, "redirect_uri": ritorno,
                                "client_id": cliente, "code_verifier": verifica, "resource": Self.mcp.absoluteString], cliente: cliente)
    }

    private static func casuale() -> String {
        b64(SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }
    private static func b64(_ d: Data) -> String {
        d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}

/// Piccolo server su 127.0.0.1 che riceve il ritorno dal browser. Tutto lo stato vive sulla sua coda.
private final class Ritorno: @unchecked Sendable {
    private let coda = DispatchQueue(label: "marea.ritorno")
    private let ascolto: NWListener
    private var attesaPorta: CheckedContinuation<UInt16, Error>?
    private var attesaCodice: CheckedContinuation<String, Error>?
    private var stato = ""

    init() throws {
        let p = NWParameters.tcp
        p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        ascolto = try NWListener(using: p)
    }

    func pronto() async throws -> UInt16 {
        try await withCheckedThrowingContinuation { c in
            coda.async { [self] in
                attesaPorta = c
                ascolto.stateUpdateHandler = { [weak self] s in
                    guard let self else { return }
                    switch s {
                    case .ready: attesaPorta?.resume(returning: ascolto.port!.rawValue); attesaPorta = nil
                    case .failed(let e): attesaPorta?.resume(throwing: e); attesaPorta = nil
                    default: break
                    }
                }
                ascolto.newConnectionHandler = { [weak self] in self?.servi($0) }
                ascolto.start(queue: coda)
            }
        }
    }

    func codice(stato s: String) async throws -> String {
        try await withCheckedThrowingContinuation { c in
            coda.async { [self] in
                stato = s; attesaCodice = c
                coda.asyncAfter(deadline: .now() + 300) { [weak self] in
                    self?.finisci(.failure(ErroreLettura.messaggio(T("Accesso non completato", "Sign-in not completed"))))
                }
            }
        }
    }

    func chiudi() { coda.async { [self] in finisci(.failure(CancellationError())); ascolto.cancel() } }

    private func finisci(_ r: Result<String, Error>) { attesaCodice?.resume(with: r); attesaCodice = nil }

    private func servi(_ n: NWConnection) {
        n.start(queue: coda)
        n.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] d, _, _, _ in
            guard let self, let d, let riga = String(decoding: d, as: UTF8.self).split(separator: "\r\n").first,
                  let percorso = riga.split(separator: " ").dropFirst().first,
                  let u = URLComponents(string: "http://127.0.0.1\(percorso)"), u.path == "/callback" else { n.cancel(); return }
            let q = Dictionary((u.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
            // Uno stato diverso non appartiene a questo accesso: si ignora e si continua ad aspettare.
            guard !stato.isEmpty, q["state"] == stato else { n.cancel(); return }
            let ok = q["code"] != nil
            let testo = ok ? T("Higgsfield è collegato. Puoi chiudere questa scheda.", "Higgsfield is connected. You can close this tab.") : T("Accesso annullato. Puoi chiudere questa scheda.", "Sign-in cancelled. You can close this tab.")
            let html = "<!doctype html><meta charset=utf-8><title>Marea</title><body style='font:17px -apple-system;display:grid;place-items:center;height:90vh'>\(testo)"
            let risposta = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(html.utf8.count)\r\nConnection: close\r\n\r\n\(html)"
            n.send(content: Data(risposta.utf8), completion: .contentProcessed { _ in n.cancel() })
            finisci(q["code"].map { .success($0) } ?? .failure(ErroreLettura.messaggio(T("Accesso annullato", "Sign-in cancelled"))))
        }
    }
}
