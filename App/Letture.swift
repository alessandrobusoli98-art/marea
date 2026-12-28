import Foundation

enum Servizio: String, CaseIterable, Identifiable, Codable {
    case claude, creditoClaude, chatgpt, higgsfield, fal, elevenlabs, fish, ram
    var id: String { rawValue }
    var nome: String {
        switch self {
        case .claude: "Claude"
        case .creditoClaude: T("Credito API Claude", "Claude API credit")
        case .chatgpt: T("ChatGPT e Codex", "ChatGPT and Codex")
        case .higgsfield: "Higgsfield"
        case .fal: "Fal.ai"
        case .elevenlabs: "ElevenLabs"
        case .fish: "Fish Audio"
        case .ram: T("RAM del Mac", "Mac memory")
        }
    }
}

struct Finestra: Equatable, Identifiable {
    var nome: String
    var usato: Double          // 0…100
    var azzeramento: Date?
    var id: String { nome }
}

enum Gravita { case normale, attenzione, critica }

struct Lettura: Equatable {
    var valore: String?        // cifra in evidenza
    var unita: String?
    var finestre: [Finestra] = []
    var nota: String?
    var stato: Gravita?        // se assente si ricava dal consumo

    /// La finestra più vicina al limite: è quella che ti fermerebbe per prima.
    var principale: Finestra? { finestre.max { $0.usato < $1.usato } }
    var sintesi: String { principale.map { Formati.percento($0.usato) } ?? valore ?? T("n.d.", "n/a") }
    var gravita: Gravita {
        if let stato { return stato }
        let u = principale?.usato ?? 0
        return u >= 95 ? .critica : u >= 80 ? .attenzione : .normale
    }
}

enum ErroreLettura: LocalizedError, Equatable {
    case daCollegare
    case permesso
    case messaggio(String)
    var errorDescription: String? {
        switch self {
        case .daCollegare: T("Da collegare", "Not connected")
        case .permesso: T("La chiave non ha il permesso di leggere il saldo", "This key is not allowed to read the balance")
        case .messaggio(let m): m
        }
    }
}

/// Interpretazione delle risposte, separata dalla rete per poterla provare.
enum Interpreta {
    typealias JSON = [String: Any]

    static func json(_ d: Data) throws -> JSON {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? JSON else {
            throw ErroreLettura.messaggio(T("Risposta non leggibile", "Unreadable response"))
        }
        return j
    }

    static func numero(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }

    static func data(_ v: Any?) -> Date? { numero(v).map { Date(timeIntervalSince1970: $0) } }

    /// Se l'azzeramento è già passato, il consumo salvato non vale più.
    static func finestra(_ nome: String, _ j: Any?, chiaveUso: String, chiaveReset: String, ora: Date) -> Finestra? {
        guard let j = j as? JSON, let usato = numero(j[chiaveUso]) else { return nil }
        let reset = data(j[chiaveReset])
        if let reset, reset <= ora { return Finestra(nome: nome, usato: 0, azzeramento: nil) }
        return Finestra(nome: nome, usato: min(max(usato, 0), 100), azzeramento: reset)
    }

    /// Testo di `/usage`: "Current session: 50% used · 2h 50m of 5h · resets Dec 28 at 4pm (Europe/Rome)".
    static func claude(_ testo: String, ora: Date = .now) throws -> Lettura {
        func cerca(_ nome: String, _ etichetta: String) -> Finestra? {
            guard let riga = testo.split(whereSeparator: \.isNewline).first(where: { $0.hasPrefix(etichetta + ":") }),
                  let m = riga.firstMatch(of: /: (\d+(?:\.\d+)?)% used/), let usato = Double(m.1) else { return nil }
            let reset = riga.firstMatch(of: /resets (.+?) \(([^)]+)\)/).flatMap { azzeramento(String($0.1), fuso: String($0.2), ora: ora) }
            return Finestra(nome: nome, usato: min(usato, 100), azzeramento: reset)
        }
        let f = [cerca(T("5 ore", "5 hours"), "Current session"), cerca(T("Settimana", "Week"), "Current week (all models)")].compactMap { $0 }
        guard !f.isEmpty else { throw ErroreLettura.messaggio(T("Claude Code non fornisce i limiti", "Claude Code returned no limits")) }
        return Lettura(finestre: f)
    }

    /// "Dec 28 at 4pm", "Dec 28 at 4:30pm" o "Jan 4, 2027 at 2am": l'anno compare solo se è diverso da quello in corso.
    private static func azzeramento(_ s: String, fuso: String, ora: Date) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: fuso) ?? .current
        var cal = Calendar(identifier: .gregorian); cal.timeZone = f.timeZone
        let conAnno = s.contains(",") ? s : s.replacingOccurrences(of: " at ", with: ", \(cal.component(.year, from: ora)) at ")
        for formato in ["MMM d, yyyy 'at' ha", "MMM d, yyyy 'at' h:mma"] {
            f.dateFormat = formato
            if let d = f.date(from: conAnno) { return d }
        }
        return nil
    }

    static func creditoClaude(_ d: Data) throws -> Lettura {
        let j = try json(d)
        if j["su_credito"] as? Bool == true {
            let fine = data(j["reset_settimanale"]).map { T("Credito API, fino a", "API credit, until") + " \(Formati.momento($0))" }
            return Lettura(valore: T("In uso", "In use"), nota: fine ?? T("Credito API", "API credit"))
        }
        return Lettura(valore: T("Di riserva", "Standby"), nota: T("Credito API, entra al 95% della settimana", "API credit, starts at 95% of the week"))
    }

    static func codex(_ risultato: JSON, ora: Date = .now) throws -> Lettura {
        guard let r = risultato["rateLimits"] as? JSON else { throw ErroreLettura.messaggio(T("Limiti non disponibili", "Limits unavailable")) }
        func nome(_ j: Any?) -> String {
            guard let m = numero((j as? JSON)?["windowDurationMins"]) else { return T("Limite", "Limit") }
            if m == 10080 { return T("Settimana", "Week") }
            return m < 1440 ? "\(Int(m / 60)) " + T("ore", "hours") : "\(Int(m / 1440)) " + T("giorni", "days")
        }
        let f = ["primary", "secondary"].compactMap {
            finestra(nome(r[$0]), r[$0], chiaveUso: "usedPercent", chiaveReset: "resetsAt", ora: ora)
        }
        guard !f.isEmpty else { throw ErroreLettura.messaggio(T("Limiti non disponibili", "Limits unavailable")) }
        return Lettura(finestre: f)
    }

    static func eleven(_ d: Data) throws -> Lettura {
        let j = try json(d)
        guard let u = numero(j["character_count"]), let t = numero(j["character_limit"]), t > 0 else {
            throw ErroreLettura.messaggio(T("Risposta non leggibile", "Unreadable response"))
        }
        return Lettura(valore: Formati.intero(max(t - u, 0)), unita: T("crediti", "credits"),
                       finestre: [Finestra(nome: T("Mese", "Month"), usato: min(u / t * 100, 100),
                                           azzeramento: data(j["next_character_count_reset_unix"]))])
    }

    static func fal(_ d: Data) throws -> Lettura {
        let c = try json(d)["credits"] as? JSON
        guard let s = numero(c?["current_balance"]) else { throw ErroreLettura.messaggio(T("Saldo non presente", "No balance in the response")) }
        return Lettura(valore: Formati.valuta(s, c?["currency"] as? String ?? "USD"), nota: T("Credito residuo", "Remaining credit"))
    }

    static func fish(_ d: Data) throws -> Lettura {
        let j = try json(d)
        guard let s = numero(j["available_credit"]) ?? numero(j["credit"]) else { throw ErroreLettura.messaggio(T("Saldo non presente", "No balance in the response")) }
        return Lettura(valore: Formati.valuta(s, "USD"), nota: T("Credito residuo", "Remaining credit"))
    }

    /// Il colore segue la pressione dichiarata dal sistema (1, 2, 4): una RAM quasi piena di per sé è normale.
    static func ram(usata: Double, totale: Double, pressione: Int32, swap: Double) -> Lettura {
        let stato: Gravita = pressione >= 4 ? .critica : pressione >= 2 ? .attenzione : .normale
        let nome = switch stato { case .normale: T("normale", "normal"); case .attenzione: T("elevata", "high"); case .critica: T("critica", "critical") }
        return Lettura(valore: Formati.giga(usata),
                       unita: T("su", "of") + " \(Formati.numero(totale / 1_073_741_824)) GB (\(Formati.percento(usata / totale * 100)))",
                       nota: T("Pressione \(nome)", "Pressure \(nome)") + ", swap \(Formati.giga(swap))", stato: stato)
    }

    static func higgsfield(saldo: JSON, spesi: Double?) throws -> Lettura {
        guard let c = numero(saldo["credits"]) else { throw ErroreLettura.messaggio(T("Saldo non presente", "No balance in the response")) }
        var note: [String] = []
        if let p = saldo["subscription_plan_type"] as? String { note.append(T("Piano \(p.capitalized)", "\(p.capitalized) plan")) }
        if let spesi { note.append("\(Formati.numero(spesi)) " + T("spesi in 30 giorni", "spent in 30 days")) }
        return Lettura(valore: Formati.numero(c), unita: T("crediti", "credits"), nota: note.isEmpty ? nil : note.joined(separator: ", "))
    }

    /// Spesa netta (consumi meno rimborsi) dopo `da`; `continua` è vero se servono altre pagine.
    static func spesa(_ voci: [JSON], da: Date) -> (spesi: Double, continua: Bool) {
        let iso = ISO8601DateFormatter(); iso.formatOptions = [.withInternetDateTime]
        var tot = 0.0
        for v in voci {
            let testo = (v["created_at"] as? String ?? "").replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
            guard let quando = iso.date(from: testo) else { continue }
            if quando < da { return (tot, false) }
            if ["spend", "refund"].contains(v["action"] as? String ?? "") { tot -= numero(v["credits"]) ?? 0 }
        }
        return (tot, !voci.isEmpty)
    }

    /// Risposta MCP: JSON semplice oppure flusso SSE con righe `data:`.
    static func mcp(_ d: Data, id: Int) throws -> JSON {
        var candidati = [d]
        if let s = String(data: d, encoding: .utf8) {
            candidati += s.split(whereSeparator: \.isNewline).filter { $0.hasPrefix("data:") }.map { Data($0.dropFirst(5).utf8) }
        }
        for c in candidati {
            guard let j = try? JSONSerialization.jsonObject(with: c) as? JSON, numero(j["id"]) == Double(id) else { continue }
            if let e = j["error"] as? JSON { throw ErroreLettura.messaggio(e["message"] as? String ?? T("Errore del server", "Server error")) }
            if let r = j["result"] as? JSON { return r }
        }
        throw ErroreLettura.messaggio(T("Risposta non leggibile", "Unreadable response"))
    }

    static func contenutoStrumento(_ r: JSON) throws -> JSON {
        if r["isError"] as? Bool == true { throw ErroreLettura.messaggio(T("Higgsfield ha rifiutato la richiesta", "Higgsfield refused the request")) }
        if let s = r["structuredContent"] as? JSON { return s }
        for c in r["content"] as? [JSON] ?? [] {
            if let t = c["text"] as? String, let j = try? json(Data(t.utf8)) { return j }
        }
        throw ErroreLettura.messaggio(T("Risposta non leggibile", "Unreadable response"))
    }
}

enum Formati {
    static var locale: Locale { Lingua.locale }
    static func intero(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0)).grouping(.automatic).locale(locale)) }
    static func numero(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) }
    static func giga(_ byte: Double) -> String {
        (byte / 1_073_741_824).formatted(.number.precision(.fractionLength(1)).locale(locale)) + " GB"
    }
    static func valuta(_ v: Double, _ c: String) -> String { v.formatted(.currency(code: c).presentation(.narrow).locale(locale)) }
    static func percento(_ v: Double) -> String { "\(Int(v.rounded()))%" }

    static func momento(_ d: Date, ora: Date = .now) -> String {
        let o = d.formatted(.dateTime.hour().minute().locale(locale))
        if Calendar.current.isDate(d, inSameDayAs: ora) { return o }
        if d.timeIntervalSince(ora) < 7 * 86400 { return d.formatted(.dateTime.weekday(.abbreviated).locale(locale)) + " " + o }
        return d.formatted(.dateTime.day().month(.abbreviated).locale(locale))
    }
}
