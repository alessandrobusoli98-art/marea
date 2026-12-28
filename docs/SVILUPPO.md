# Sviluppo: Marea
Percorso: app nativa Mac · Livello: di effetto · Motore di animazione: molle proprie + SwiftUI

Striscia nera a scomparsa sul bordo sinistro con i consumi dei servizi AI.

## Decisioni
- 2026-12-28 · apertura solo scendendo lungo il bordo sinistro dal terzo alto verso il centro; il pannello esce sempre a metà schermo · niente aperture accidentali
- 2026-12-28 · loghi a colori, un dato per riga, nero lucido, 124 pt · poco spazio sullo schermo
- 2026-12-28 · per riga si mostra la finestra più vicina al limite; il resto nell'etichetta accanto alla riga sotto il cursore
- 2026-12-28 · credito API Claude visibile solo quando è in uso (il saldo residuo non è letto)
- 2026-12-28 · riga RAM in GB, aggiornata ogni secondo solo a pannello aperto; il colore segue la pressione di memoria del sistema, non la percentuale
- 2026-12-28 · ali allungate a 84 pt provate e scartate dall'utente: restano i raccordi da 26 pt
- 2026-12-28 · 1.1: inglese o italiano secondo la lingua del Mac (`T(it, en)` in `App/Lingua.swift`), servizi nascondibili, ElevenLabs collegabile dal pannello

## Fonti
- Claude: `claude -p "/usage"` senza impostazioni personali, a costo zero, circa 6 s (il file della statusline usato prima restava fermo lavorando da VS Code)
- ChatGPT/Codex: `codex app-server`, account/rateLimits/read
- Higgsfield: MCP ufficiale, OAuth PKCE proprio, gettoni nel Portachiavi
- Fal.ai / Fish Audio: chiavi dedicate con permesso Billing / billing:read, nel Portachiavi
- ElevenLabs: chiave nel Portachiavi, altrimenti ~/.jarvis/elevenlabs_key in sola lettura
- RAM: host_statistics64 (app + riservata + compressa, come Monitoraggio Attività), pressione e swap da sysctl

## Comandi
`Scripts/build.sh --installa` · argomenti di prova: `--dimostra` (resta aperto), `--lento`
`Scripts/anteprima.sh`: GIF, video e immagine social con dati finti · `PROFILO_NOTARILE=nome Scripts/dmg.sh`: DMG autenticato; poi aggiornare versione e sha256 in `Casks/marea.rb`

## Verifiche 2026-12-28
- Test automatici: letture, gesto, forma, molle
- Gesto con cursore reale: apre solo scorrendo verso il basso; sosta, risalita e discesa breve non aprono
- Da chiuso: 0 CPU a cursore fermo
- Fal.ai, Higgsfield e Fish Audio collegati; saldi di Fal.ai e Higgsfield confrontati con le rispettive fonti
- Non verificati: più monitor, VoiceOver, modalità Riduci movimento
- `Marea --collega fal|fish|higgsfield` da Terminale: chiave dagli appunti, stampa solo l'esito
