# Changelog

Una sezione `## vX.Y.Z — AAAA-MM-GG` per versione, la più recente in alto. Le versioni sono
tag git su `main`, senza GitHub Release: `scripts/aggiorna.sh` aggiorna il server con
`git pull`, quindi ogni commit su `main` va in produzione appena lo si lancia. Le variabili nuove
di `.env.template` sono indicate esplicitamente.

## Non rilasciato

### Documentazione

- `CLAUDE.md` e badge del `README.md`: linee guida v2.6, nessuna azione per questo repo (Refs #11).

## v1.6.0 — 2027-01-02

### Aggiunto

- `.github/dependabot.yml`: ogni lunedì Dependabot apre una pull request se escono nuove versioni
  dell'immagine di Caddy (`docker-compose.yml`) o delle action della CI (Refs #9).

### Documentazione

- Contratto § 2.6 e checklist del § 5: un altro progetto chiede le modifiche a questo repo con
  una issue (linee guida v2.1, § 16 punto 9), non le consegna più all'utente (Refs #6).
- `CLAUDE.md` conforme alle linee guida v2.3: sezione «Issue» aggiornata (colonne della board,
  § 16 punto 11) (Refs #7).
- `CLAUDE.md` conforme alle linee guida v2.4 (per l'archetipo C nessuna azione) (Refs #8).
- `CLAUDE.md` conforme alle linee guida v2.5 (per il frontend nessuna azione) (Refs #10).

### Azioni per gli altri progetti

- Nessuna.

## v1.5.0 — 2027-01-01

### Cambiato

- Registro degli accessi (snippet `comune`, tutti i siti): da `stdout` al file
  `/var/log/caddy/accessi.log` nel nuovo volume `caddy_log`, ruotato ogni giorno e cancellato dopo
  180 giorni; gli accessi non si leggono più con `docker compose logs`. Log del container limitati
  a 3 file da 10 MB. Contratto § 2.6 (`import comune`) aggiornato. Chiesto da Tana (Refs #4).

### Azioni per gli altri progetti

- Nessuna. Tana verifica la conservazione a 180 giorni dopo la messa in produzione.

### Documentazione

- `CLAUDE.md` conforme alle linee guida v2.2: sezione «Issue» aggiornata (chiusura della issue,
  § 16 punto 5) (Refs #5).

## v1.4.0 — 2027-01-01

### Aggiunto

- `caddy/sites/timone.caddy`: Timone su `segreteria.agescicampania.net` (alias `timone-nginx:80`) e
  la sua riga nel registro del contratto § 6, con backup alle 04:00.

### Azioni per gli altri progetti

- Timone: va installato sul server **prima** di aggiornare questo repo, altrimenti
  `segreteria.agescicampania.net` risponde 502.

### Documentazione

- `CLAUDE.md` conforme alle linee guida v1.4 (v1.3 e v1.4: per l'archetipo C nessuna azione).
- `CLAUDE.md` conforme alle linee guida v2.0: la sezione «Issue» del modello (§ 16) prende il
  posto della regola sulle segnalazioni.
- `CLAUDE.md` conforme alle linee guida v2.1: sezione «Issue» aggiornata (§ 16, punti 8-10) e
  richieste agli altri progetti con una issue nel loro repo.

## v1.3.0 — 2026-12-31

### Cambiato

- `caddy/sites/sestante.caddy`: su `auth.agescicampania.net`, `GET`/`HEAD /` senza il cookie
  `authentik_session` mostra la home pubblica di Sestante
  (`/static/dist/assets/agesci/home.html`, `Cache-Control: no-store`). Provata con Caddy 2.11.9
  e Authentik 2026.8.5.
- `caddy/sites/sestante.caddy`: su `auth.agescicampania.net`, `GET`/`HEAD /` con il cookie
  `authentik_session` mostra l'elenco delle piattaforme di Sestante
  (`/static/dist/assets/agesci/piattaforme.html`, `Cache-Control: no-store`; decisione D-27 di
  Sestante); se la sessione è scaduta, è la pagina a mandare all'accesso. Gli altri percorsi non
  cambiano. Provata con Caddy 2.11.9 e Authentik 2026.8.7.

### Azioni per gli altri progetti

- Sestante: la pagina `home.html` deve essere già in produzione (`scripts/aggiorna.sh` di
  Sestante) **prima** di aggiornare questo repo sul server, altrimenti `/` dà 404 a chi non ha
  fatto l'accesso.
- Sestante: anche la pagina `piattaforme.html` deve essere già in produzione prima di aggiornare
  questo repo sul server, altrimenti `/` dà 404 a chi ha la sessione.

### Documentazione

- `CLAUDE.md` conforme alle linee guida v1.2 (per l'archetipo C nessuna azione).

## v1.2.0 — 2026-12-30

### Cambiato

- Contratto § 3, `scripts/aggiorna.sh`, punto 2: in alternativa a `git pull --ff-only`, un
  progetto che pubblica release può passare al tag `vX.Y.Z` più recente (detached HEAD),
  eseguendo lo script da una copia temporanea e ricaricando `_comune.sh` e `_<progetto>.sh`
  dopo il checkout. È il modello già usato da Tana v1.0.16. `scripts/_comune.sh` non cambia.
- Contratto § 6, registro: il backup di Tana passa dalle 02:30 alle 03:00.

### Azioni per gli altri progetti

Nessuna: è un'opzione in più.

### Documentazione

- `CLAUDE.md`: conforme alle linee guida v1.1 (nessuna azione da fare: le due azioni della
  v1.1 erano già applicate); controllo della versione delle linee guida a ogni nuovo sviluppo.
- Prova completa sul server (fase F2): aggiornamento a v1.1.0, backup e ripristino di
  `caddy_data` riusciti, senza nuove richieste di certificati a Let's Encrypt.

## v1.1.0 — 2026-12-30

Adeguamento alle linee guida comuni v1.0.

### Aggiunto

- `scripts/backup.sh`: backup notturno del volume `caddy_data` (certificati e account ACME) e
  di `.env` in un unico archivio, con rotazione. Lo lancia il timer systemd
  `agesci-campania-web-frontend-backup.timer` alle 02:00, installato da `installa.sh` e
  `aggiorna.sh`.
- `installa_timer_systemd` in `scripts/_comune.sh`: funzione generica per le attività
  periodiche (timer systemd), utilizzabile da tutti i progetti.
- CI su GitHub Actions: shellcheck, bit eseguibile degli script, `docker compose config`,
  validazione e formattazione del Caddyfile.
- `docs/installazione.md`: installazione, aggiornamento, backup e ripristino.
- Siti `plancia.agescicampania.net` (Plancia) e `baseaiello.agescicampania.net` (Tana).

### Cambiato

- Contratto `docs/INTEGRAZIONE.md` § 3: `_comune.sh` è **obbligatorio** come copia identica,
  controllata in CI; `backup.sh` con timer notturno è obbligatorio; registro con l'orario
  del backup di ogni progetto.
- `CLAUDE.md` conforme alle linee guida comuni v1.0 (archetipo C, deroghe, fasi).
- Caddyfile formattato con `caddy fmt`.

### Corretto

- `richiedi_comandi` in `_comune.sh` controlla subito l'accesso a Docker: chi lancia gli
  script con un utente fuori dal gruppo `docker` riceve «eseguire come l'utente delle app»
  invece di un falso «rete agesci-proxy mancante».

### Variabili nuove in `.env.template`

- `BACKUP_DIR` (facoltativa, predefinita `backups`): cartella degli archivi di backup.
- `BACKUP_GIORNI` (facoltativa, predefinita `14`): giorni di conservazione degli archivi.

### Azioni per gli altri progetti

Prompt pronti per ogni repo: [`docs/azioni/v1.1.0.md`](docs/azioni/v1.1.0.md).

- Ricopiare `scripts/_comune.sh` da questo repo e sostituire la propria funzione del timer
  di backup con `installa_timer_systemd`.
- Aggiungere in CI il confronto di `_comune.sh` con quello di questo repo (contratto § 3).

## v1.0.0 — 2026-11-16

Prima versione in produzione.

- Reverse proxy Caddy per le piattaforme `*.agescicampania.net`, unico ingresso sulle porte
  80/443, certificati solo Let's Encrypt.
- Rete Docker condivisa `agesci-proxy` e sito di Sestante.
- `scripts/installa.sh` e `scripts/aggiorna.sh` (validazione e reload senza downtime),
  eseguibili dall'utente delle app senza sudo.
- Avvio al boot con la unit systemd `agesci-campania-web-frontend.service`; funzione
  `installa_servizio_systemd` per le unit dei progetti.
- Contratto `docs/INTEGRAZIONE.md` per collegare gli altri progetti.
- Dominio spostato da `agescicampania.org` a `agescicampania.net`.
