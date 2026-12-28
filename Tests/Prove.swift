import XCTest

final class Prove: XCTestCase {
    let ora = Date(timeIntervalSince1970: 1_798_454_300)
    override func setUp() { Lingua.italiana = true }
    func d(_ s: String) -> Data { Data(s.utf8) }

    func testClaude() throws {
        let testo = """
        You are currently using your subscription to power your Claude Code usage

        Current session: 50% used · 2h 50m of 5h · resets Dec 28 at 4pm (Europe/Rome)
        Current week (all models): 10% used · day 1 of 7 · resets Jan 4, 2027 at 2am (Europe/Rome)
        Current week (Fable): 0% used · resets Jan 4, 2027 at 2am (Europe/Rome)

          80%  Check which models your subagents use
        """
        let l = try Interpreta.claude(testo, ora: ora)
        XCTAssertEqual(l.finestre.map(\.usato), [50, 10]); XCTAssertEqual(l.sintesi, "50%")
        XCTAssertEqual(l.finestre.map { $0.azzeramento?.timeIntervalSince1970 }, [1_798_470_000, 1_799_024_400])
    }
    func testClaudeVarianti() throws {
        let l = try Interpreta.claude("Current session: 7% used · resets Dec 28 at 4:30pm (Europe/Rome)", ora: ora)
        XCTAssertEqual(l.finestre.first?.azzeramento?.timeIntervalSince1970, 1_798_471_800)
        let z = try Interpreta.claude("Current session: 0% used", ora: ora)
        XCTAssertEqual(z.sintesi, "0%"); XCTAssertNil(z.finestre[0].azzeramento)
        XCTAssertThrowsError(try Interpreta.claude("Please log in", ora: ora))
    }
    func testFinestraScadutaTornaAZero() {
        let f = Interpreta.finestra("5 ore", ["u": 88, "r": 1_798_410_000], chiaveUso: "u", chiaveReset: "r", ora: ora)
        XCTAssertEqual(f?.usato, 0); XCTAssertNil(f?.azzeramento)
    }
    func testCredito() throws {
        XCTAssertEqual(try Interpreta.creditoClaude(d(#"{"su_credito":false}"#)).valore, "Di riserva")
        XCTAssertEqual(try Interpreta.creditoClaude(d(#"{"su_credito":true,"reset_settimanale":1799024400}"#)).valore, "In uso")
    }
    func testCodex() throws {
        let l = try Interpreta.codex(["rateLimits": ["primary": ["usedPercent": 7, "windowDurationMins": 300, "resetsAt": 1798472274], "secondary": ["usedPercent": 3, "windowDurationMins": 10080, "resetsAt": 1799059074]]], ora: ora)
        XCTAssertEqual(l.finestre.map(\.nome), ["5 ore", "Settimana"])
    }
    func testSaldi() throws {
        XCTAssertTrue(try Interpreta.fal(d(#"{"username":"x","credits":{"current_balance":24.5,"currency":"USD"}}"#)).valore!.contains("24,50"))
        XCTAssertTrue(try Interpreta.fish(d(#"{"credit":"9.27","available_credit":"8.10"}"#)).valore!.contains("8,10"))
        let e = try Interpreta.eleven(d(#"{"character_count":2012,"character_limit":40000,"next_character_count_reset_unix":1799577165}"#))
        XCTAssertEqual(e.valore, "37.988"); XCTAssertEqual(e.sintesi, "5%"); XCTAssertEqual(e.finestre[0].usato, 5.03, accuracy: 0.01)
        XCTAssertThrowsError(try Interpreta.fal(d("{}")))
    }
    func testInglese() throws {
        Lingua.italiana = false
        let l = try Interpreta.claude("Current session: 7% used", ora: ora)
        XCTAssertEqual(l.finestre.map(\.nome), ["5 hours"])
        XCTAssertEqual(ErroreLettura.daCollegare.localizedDescription, "Not connected")
    }
    func testRam() {
        let g = 1_073_741_824.0
        let l = Interpreta.ram(usata: 23 * g, totale: 24 * g, pressione: 1, swap: 1.25 * g)
        XCTAssertEqual(l.sintesi, "23,0 GB"); XCTAssertEqual(l.unita, "su 24 GB (96%)")
        XCTAssertEqual(l.gravita, .normale, "conta la pressione, non il riempimento")
        XCTAssertEqual(Interpreta.ram(usata: g, totale: 24 * g, pressione: 2, swap: 0).gravita, .attenzione)
        XCTAssertEqual(Interpreta.ram(usata: g, totale: 24 * g, pressione: 4, swap: 0).gravita, .critica)
        XCTAssertEqual(Lettura(finestre: [Finestra(nome: "x", usato: 85)]).gravita, .attenzione)
        XCTAssertEqual(Lettura(finestre: [Finestra(nome: "x", usato: 95)]).gravita, .critica)
    }
    func testSpesaHiggsfield() {
        let v: [[String: Any]] = [["credits": -2.5, "action": "spend", "created_at": "2026-12-25T22:31:09.117227Z"],
                                  ["credits": 2, "action": "refund", "created_at": "2026-12-24T22:31:09Z"],
                                  ["credits": 1000, "action": "grant", "created_at": "2026-12-23T22:31:09Z"],
                                  ["credits": -50, "action": "spend", "created_at": "2026-10-01T22:31:09Z"]]
        let r = Interpreta.spesa(v, da: ora.addingTimeInterval(-30 * 86400))
        XCTAssertEqual(r.spesi, 0.5); XCTAssertFalse(r.continua)
    }
    func testMCP() throws {
        let sse = "event: message\ndata: {\"jsonrpc\":\"2.0\",\"id\":2,\"result\":{\"content\":[{\"type\":\"text\",\"text\":\"{\\\"credits\\\":634.5}\"}]}}\n\n"
        let j = try Interpreta.contenutoStrumento(Interpreta.mcp(d(sse), id: 2))
        XCTAssertEqual(try Interpreta.higgsfield(saldo: j, spesi: nil).sintesi, "634,5")
        XCTAssertThrowsError(try Interpreta.mcp(d("<html>"), id: 2))
    }
    func testMollaArrivaESiFerma() {
        var m = Molla(0, rigidita: 260, smorzamento: 0.66); m.bersaglio = 324
        var t = 0.0; while !m.ferma, t < 3 { m.avanza(1 / 120); t += 1 / 120 }
        XCTAssertEqual(m.valore, 324); XCTAssertLessThan(t, 1)
    }
    private func percorri(_ ys: [Double], passo: Double = 0.01) -> Double {
        var g = GestoBordo(); var massimo = 0.0
        for (i, y) in ys.enumerated() { massimo = max(massimo, g.muovi(y: y, tempo: Double(i) * passo, altezza: 1000)) }
        return massimo
    }
    private func tratto(_ a: Double, _ b: Double, _ passo: Double) -> [Double] { Array(stride(from: a, through: b, by: passo)) }
    func testGestoDallAltoAlCentro() {
        XCTAssertEqual(percorri(tratto(0, 500, 5)), 1)
        XCTAssertEqual(percorri([0, 480]), 1, "scatto veloce")
        XCTAssertEqual(percorri(tratto(400, 900, 5)), 0, "partenza dal centro")
        XCTAssertEqual(percorri(tratto(500, 0, -5)), 0, "risalita")
        XCTAssertEqual(percorri([Double](repeating: 100, count: 200)), 0, "cursore fermo")
        XCTAssertLessThan(percorri(tratto(0, 300, 5)), 1, "discesa interrotta")
        XCTAssertLessThan(percorri(tratto(0, 600, 100), passo: 0.8), 0.5, "discesa a scatti")
    }
    func testFormaResistente() {
        for w in [0, 0.6, 3, 24, 60, 324, 360.0] { for h in [1, 16, 260.0] {
            let b = FormaLiquida(larghezza: w, mezzaAltezza: h, centro: 400, spinta: 40).path(in: .zero).boundingRect
            if w > 0.5 { XCTAssertTrue(b.width.isFinite && b.maxX <= w + 29) }
        } }
    }
    @MainActor func testPannelloDentroLoSchermo() {
        let l = Liquido(); l.altezzaSchermo = 900; l.altezzaContenuto = 500
        l.vai(.aperto, cursore: 5)
        XCTAssertGreaterThanOrEqual(l.y.bersaglio - l.h.bersaglio, 0)
        XCTAssertTrue(l.contiene(CGPoint(x: 100, y: l.y.bersaglio)))
        l.vai(.chiuso); XCTAssertEqual(l.w.bersaglio, 0)
    }
}
