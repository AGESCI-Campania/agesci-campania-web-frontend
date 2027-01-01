# Integrazione di un progetto con il frontend web AGESCI Campania

Istruzioni per chi sviluppa o mantiene una piattaforma pubblicata su `*.agescicampania.net`
(Sestante, Plancia, nota spese, Tana, …), **in particolare per gli agenti Claude Code che
lavorano nei repository dei singoli progetti**. Leggere per intero prima di modificare
Docker Compose, nginx, impostazioni HTTP/HTTPS o script di deploy di un progetto.

Sorgente: `docs/INTEGRAZIONE.md` nel repo
[`AGESCI-Campania/agesci-campania-web-frontend`](https://github.com/AGESCI-Campania/agesci-campania-web-frontend).
Versione sempre aggiornata, leggibile senza autenticazione:
<https://raw.githubusercontent.com/AGESCI-Campania/agesci-campania-web-frontend/main/docs/INTEGRAZIONE.md>

> **Dominio**: tutte le piattaforme sono pubblicate su **`*.agescicampania.net`**, non più
> su `agescicampania.org` (abbandonato per un problema con il registrar, prima di andare in
> produzione). Se un progetto contiene ancora riferimenti a `.org`, va aggiornato ogni
> **nome host / URL** `*.agescicampania.org`
> (host consentiti, origini CSRF, base URL, issuer/discovery OIDC di Sestante, redirect URI
> OAuth registrati presso Google/Microsoft/Apple, dominio del `Site` Django, documentazione)
> e ogni **indirizzo email** `@agescicampania.org`, che passa a `@agescicampania.net`
> (mittenti, destinatari, account SMTP/OAuth, admin, dati iniziali, fixture).

---

## 1. Architettura

Sul server gira **un solo reverse proxy, Caddy**, che è l'unico container a esporre porte
su Internet (80, 443). Caddy termina TLS con certificati **Let's Encrypt** ottenuti e
rinnovati automaticamente, e inoltra il traffico ai progetti attraverso la rete Docker
condivisa `agesci-proxy`.

```
Internet ──443──► Caddy ──rete agesci-proxy──► sestante-server:9000
                                          ├──► plancia-nginx:80
                                          ├──► notaspese-nginx:80
                                          └──► tana-nginx:80
```

Ogni progetto vive nel proprio repo, clonato sul server in `/opt/<nome-repo>`, con il
proprio `docker-compose.yml`. Gli nginx interni ai progetti restano (file statici, buffering,
proxy verso gunicorn/uvicorn), ma parlano **solo HTTP** e solo sulla rete Docker.

## 2. Regole obbligatorie per ogni progetto

### 2.1 Rete e nome del container d'ingresso

- Il container che riceve il traffico (di solito `nginx`, oppure direttamente l'app) si
  collega alla rete **esterna** `agesci-proxy` con un **alias univoco**
  `<progetto>-<servizio>` (es. `plancia-nginx`). Caddy lo raggiunge con quel nome.
- Solo il container d'ingresso va su `agesci-proxy`. Database, cache, worker restano sulla
  rete `default` del progetto.
- Va fatto in `docker-compose.override.yml` (o nel compose del progetto), così:

```yaml
services:
  nginx:
    networks:
      default:
      agesci-proxy:
        aliases:
          - plancia-nginx

networks:
  agesci-proxy:
    external: true
```

### 2.2 Nessuna porta pubblicata

- **Non** usare `ports:` verso `0.0.0.0`. Solo Caddy pubblica porte.
- È ammesso, per debug dal server, pubblicare su loopback: `"127.0.0.1:<porta>:80"`.
  Scegliere una porta non usata da altri progetti (vedi tabella in fondo).

### 2.3 Niente TLS nel progetto

- Niente certbot, niente certificati, niente `listen 443` negli nginx interni, niente
  redirect HTTP→HTTPS nel progetto: lo fa Caddy.
- L'nginx interno ascolta su `80` in HTTP.

### 2.4 Header inoltrati (il punto più facile da sbagliare)

Caddy invia al progetto `Host` originale, `X-Forwarded-Proto: https`,
`X-Forwarded-Host` e `X-Forwarded-For`. L'nginx interno deve **passare i valori ricevuti
da Caddy**, non ricalcolarli: `$scheme` dentro il container vale `http`.

```nginx
location / {
    proxy_pass http://app:8000;
    proxy_set_header Host              $host;
    proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;   # NON $scheme
    proxy_set_header X-Forwarded-Host  $http_x_forwarded_host;
    proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
}
```

Sintomi se è sbagliato: redirect infiniti, errori CSRF ("Origin checking failed"),
callback OIDC/OAuth generate con `http://`, cookie `Secure` non impostati.

WebSocket: Caddy li inoltra senza configurazione; l'nginx interno, se presente, deve
avere i consueti `proxy_http_version 1.1` + header `Upgrade`/`Connection`.

Dimensione upload: Caddy non impone limiti; il limite effettivo è `client_max_body_size`
dell'nginx interno.

### 2.5 Applicazioni Django

```python
SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
USE_X_FORWARDED_HOST = True
ALLOWED_HOSTS = ["plancia.agescicampania.net"]
CSRF_TRUSTED_ORIGINS = ["https://plancia.agescicampania.net"]
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True
# SECURE_SSL_REDIRECT non necessario (lo fa Caddy); se attivo funziona solo con
# SECURE_PROXY_SSL_HEADER configurato come sopra.
```

Altri framework: configurare l'equivalente "trust proxy headers" limitandolo alle reti
private Docker (`172.16.0.0/12`).

### 2.6 Il blocco sito in Caddy

La configurazione Caddy di ogni progetto è un file `caddy/sites/<progetto>.caddy` **in
questo repo** (`agesci-campania-web-frontend`), non nel repo del progetto:

```caddy
# Plancia — https://github.com/AGESCI-Campania/plancia
plancia.agescicampania.net {
	import comune
	reverse_proxy plancia-nginx:80
}
```

- `import comune` è obbligatorio (compressione, HSTS, registro degli accessi in JSON nel file
  `/var/log/caddy/accessi.log` del proxy, conservato 180 giorni).
- Il nome dopo `reverse_proxy` è l'alias del § 2.1, con la porta interna del container.
- **Un agente che lavora nel repo di un progetto non modifica questo repo**: chiede la modifica
  con una issue qui (`gh issue create -R AGESCI-Campania/agesci-campania-web-frontend`, linee
  guida § 16 punto 9), con il contenuto del file già pronto e il modo di verificarlo.
- Il file va aggiunto e deployato (`scripts/aggiorna.sh` di questo repo) **dopo** che il
  container del progetto è attivo sulla rete e il DNS punta al server.

### 2.7 Avvio automatico al boot

Due meccanismi complementari, entrambi obbligatori:

- **Restart policy**: **ogni** servizio del compose (non solo quello d'ingresso) ha
  `restart: unless-stopped`. È ciò che riavvia i container dopo un crash o un riavvio del
  demone Docker.
- **Unit systemd** `/etc/systemd/system/<nome-repo>.service`, installata e abilitata da
  `scripts/installa.sh` (e reinstallata da `scripts/aggiorna.sh` se cambia) tramite la
  funzione `installa_servizio_systemd` di `scripts/_comune.sh`. Al boot esegue
  `docker compose up -d --wait` nella directory del repo, **dopo** il reverse proxy:

```bash
installa_servizio_systemd "<nome-repo>" "$UNIT_PROXY"   # UNIT_PROXY è definita in _comune.sh
```

  Se il progetto dipende da un altro progetto per avviarsi, aggiungere anche la sua unit
  (es. `sestante.service`). Il login SSO via Sestante **non** è una dipendenza d'avvio:
  serve solo a runtime.

La unit generata (non scriverla a mano, non aggiungere `Requires=`, `ExecStop=` o
`docker compose down`):

```ini
[Unit]
Wants=docker.service network-online.target agesci-campania-web-frontend.service
After=docker.service network-online.target agesci-campania-web-frontend.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/opt/<nome-repo>
ExecStart=/usr/bin/docker compose up -d --wait
TimeoutStartSec=300
```

- `--wait` fa terminare la unit solo a servizi `healthy`: chi viene dopo (`After=`) trova
  le dipendenze pronte. Per questo servono i `healthcheck` nel compose.
- Niente `ExecStop`: allo spegnimento i container li ferma Docker. Per fermare un progetto
  in manutenzione usare `docker compose stop`; al boot successivo la unit lo riavvia.
- Niente cron `@reboot` né altri script di avvio.

Comandi utili: `systemctl status <nome-repo>`, `systemctl restart <nome-repo>` (riesegue
`up -d --wait`), `systemctl list-dependencies --after <nome-repo>`.

## 3. Script del server (obbligatori)

Ogni progetto ha tre script in `scripts/`: `installa.sh`, `aggiorna.sh` e `backup.sh`. Sul
server si eseguono dalla root del repo (`/opt/<repo>`) come utente **`agesci`**, che è
proprietario dei repo, sta nel gruppo `docker` e **non ha sudo**. Gli script quindi non devono
richiedere root: niente `sudo` diretto e niente scritture fuori dal repo. Fanno eccezione solo
le unit systemd, gestite da `installa_servizio_systemd` e `installa_timer_systemd`: senza sudo,
queste funzioni stampano il comando da far eseguire all'amministratore e lo script prosegue.

### `scripts/_comune.sh` — funzioni condivise

- Ogni progetto **deve** avere in `scripts/_comune.sh` una **copia identica** del file di
  questo repo. Contiene rete, `.env`, attesa degli healthcheck, controllo delle variabili
  nuove e unit e timer systemd.
- Non si modifica mai nel progetto. Per aggiornarlo lo si ricopia da qui:
  ```bash
  curl -fsSL https://raw.githubusercontent.com/AGESCI-Campania/agesci-campania-web-frontend/main/scripts/_comune.sh -o scripts/_comune.sh
  ```
  Se serve una funzione nuova per tutti, la si propone in questo repo.
- Le funzioni del singolo progetto stanno in `scripts/_<progetto>.sh`, caricato dopo
  `_comune.sh`.
- La CI del progetto confronta il file con quello di questo repo e fallisce se è diverso:
  ```bash
  curl -fsSL https://raw.githubusercontent.com/AGESCI-Campania/agesci-campania-web-frontend/main/scripts/_comune.sh -o /tmp/_comune.sh
  diff -u /tmp/_comune.sh scripts/_comune.sh
  ```

### `scripts/installa.sh` — prima installazione

1. `#!/usr/bin/env bash` + `set -euo pipefail`, `cd` nella root del repo, messaggi in italiano.
2. Verifica prerequisiti: `docker`, `docker compose` v2, eventuali altri comandi usati,
   **esistenza della rete `agesci-proxy`** (se manca: errore "installare prima
   agesci-campania-web-frontend").
3. Se `.env` non esiste: lo crea da `.env.template`, genera i segreti con
   `openssl rand -base64 …` (mai valori fissi o deboli), `chmod 600`. **Non sovrascrive mai
   un `.env` esistente.**
4. Prepara cartelle/permessi necessari.
5. `docker compose pull` / `build`, `docker compose up -d`.
6. Passi applicativi di primo avvio (migrazioni, `collectstatic`, dati iniziali, …).
7. Attende che i servizi siano `healthy` (servono `healthcheck` nel compose).
8. Installa e abilita la unit systemd (§ 2.7): `installa_servizio_systemd "<nome-repo>" "$UNIT_PROXY"`.
9. Stampa i passi manuali residui, **incluso il blocco `caddy/sites/<progetto>.caddy`** da
   aggiungere a questo repo.

### `scripts/aggiorna.sh` — aggiornamento a una nuova release

1. Rifiuta di procedere se ci sono modifiche locali non committate (il server rispecchia git).
2. `git pull --ff-only`, poi **ri-esegue se stesso** (`exec "$0" --dopo-pull`): il pull può
   aver cambiato lo script in esecuzione.

   In alternativa, un progetto che pubblica release può passare al tag `vX.Y.Z` più recente
   (`git fetch --tags` e `git checkout <tag>`, detached HEAD) invece di `git pull --ff-only`.
   Lo script si esegue allora da una copia temporanea, perché il checkout lo sostituisce, e
   dopo il checkout ricarica `_comune.sh` e `_<progetto>.sh`: altrimenti userebbe ancora le
   funzioni della versione precedente, per esempio per le unit systemd.
3. Segnala le variabili presenti in `.env.template` ma assenti in `.env` e si ferma.
4. **Backup del database** prima di qualunque migrazione (in una cartella in `.gitignore`).
5. `pull`/`build`, `up -d`, migrazioni, `collectstatic`, …
6. Attende `healthy`; in caso di errore indica come consultare i log.
7. Richiama `installa_servizio_systemd` e `installa_timer_systemd` del backup (idempotenti:
   installano la unit se manca, la aggiornano se è cambiata).

### `scripts/backup.sh` — backup notturno

1. Crea **un solo archivio** `<repo>-AAAAMMGG-HHMMSS.tar.gz` con tutto ciò che serve per
   ripristinare il progetto e che git non contiene: dump del database, `.env` (contiene le chiavi
   senza cui il dump non basta), file caricati, volumi con dati.
2. Lo salva nella cartella `BACKUP_DIR`, `backups/` se non è impostata, esclusa da git.
3. Cancella i propri archivi più vecchi di `BACKUP_GIORNI` giorni, 14 se non è impostata. Le
   due variabili stanno in `.env.template`, commentate.
4. Scrive l'archivio con un nome nascosto (`.<nome>.parziale`) e lo rinomina solo alla fine:
   chi sincronizza la cartella non vede mai un archivio a metà. Usa `umask 027`.
5. Lo lancia ogni notte un timer systemd installato da `installa.sh` e da `aggiorna.sh`:
   ```bash
   installa_timer_systemd "<repo>-backup" "backup di <Progetto>" "*-*-* <hh:mm>" scripts/backup.sh "$UNIT_PROXY"
   ```
   Usare un orario diverso da quello degli altri progetti (vedi il registro al § 6). La
   funzione è in `_comune.sh` dalla v1.1.0 di questo repo: chi ne ha una propria in
   `_<progetto>.sh` la sostituisce con questa.
6. Il ripristino si descrive in `docs/installazione.md` del progetto e si prova almeno una
   volta prima della produzione.

Tutti gli script devono essere idempotenti dove possibile, passare `shellcheck` senza errori
ed essere eseguibili (`chmod +x`, committati con il bit eseguibile).

## 4. Procedura di messa in produzione di un progetto

1. Sul server, `agesci-campania-web-frontend` già installato (rete `agesci-proxy` esistente).
2. DNS: `<sottodominio>.agescicampania.net` → IP del server.
3. `git clone` del progetto in `/opt/<repo>` e `scripts/installa.sh`.
4. Aggiungere `caddy/sites/<progetto>.caddy` a questo repo, commit e push, poi sul server
   `/opt/agesci-campania-web-frontend/scripts/aggiorna.sh`.
5. Verificare: `curl -I https://<sottodominio>.agescicampania.net`, login, redirect, upload.

Se il progetto usa il login SSO di **Sestante** (`https://auth.agescicampania.net`), il
Provider OIDC si configura nel repo `AGESCI-Campania/sestante` come blueprint: chiedere
all'utente, non crearlo a mano.

## 5. Checklist per l'agente del progetto

- [ ] container d'ingresso su rete esterna `agesci-proxy` con alias `<progetto>-<servizio>`
- [ ] nessuna porta pubblicata su `0.0.0.0`
- [ ] nessuna configurazione TLS / certbot nel progetto
- [ ] nginx interno: `X-Forwarded-Proto $http_x_forwarded_proto`, `Host $host`
- [ ] app: proxy SSL header, host consentiti, origini CSRF con `https://`
- [ ] `healthcheck` sui servizi nel compose
- [ ] `restart: unless-stopped` su **tutti** i servizi del compose
- [ ] unit systemd installata da `installa_servizio_systemd` con dipendenza da `$UNIT_PROXY`
- [ ] `scripts/installa.sh`, `scripts/aggiorna.sh` e `scripts/backup.sh` conformi al § 3
- [ ] `scripts/_comune.sh` identico a quello di questo repo, controllato in CI; funzioni proprie in `scripts/_<progetto>.sh`
- [ ] timer del backup installato da `installa_timer_systemd`, orario annotato nel registro (§ 6)
- [ ] blocco `caddy/sites/<progetto>.caddy` chiesto con una issue in questo repo

## 6. Registro progetti

| Progetto | Sottodominio | Alias su `agesci-proxy` | Porta debug su 127.0.0.1 | Backup |
|---|---|---|---|---|
| frontend (questo repo) | — | — | — | 02:00 |
| Sestante | `auth.agescicampania.net` | `sestante-server:9000` | 9000 | 03:30 |
| Plancia | `plancia.agescicampania.net` | `plancia-nginx:80` | — | 02:30 |
| Tana | `baseaiello.agescicampania.net` | `tana-nginx:80` | — | 03:00 |
| Timone | `segreteria.agescicampania.net` | `timone-nginx:80` | — | 04:00 |

Aggiornare la tabella quando si aggiunge un progetto (stesso commit del file in `sites/`).
