# Installazione e gestione sul server

Guida per chi amministra il server delle piattaforme `*.agescicampania.net`. Il reverse proxy
si installa **per primo**, prima di qualunque altro progetto: crea la rete Docker
`agesci-proxy` a cui gli altri si collegano.

Aggiornare questa guida nello stesso commit di ogni modifica a script, variabili, servizi o
passi manuali.

## Prerequisiti

- Docker con Compose v2, systemd, git.
- Utente **`agesci`** proprietario dei repo in `/opt`, nel gruppo `docker`, senza sudo. Gli script si
  eseguono come questo utente.
- Un amministratore con sudo, una volta sola, per installare la unit e il timer systemd:
  gli script stampano il comando esatto da fargli eseguire.
- Porte 80/tcp, 443/tcp e 443/udp aperte verso Internet.
- DNS dei sottodomini puntato al server.

## Prima installazione

```bash
git clone https://github.com/AGESCI-Campania/agesci-campania-web-frontend.git /opt/agesci-campania-web-frontend
cd /opt/agesci-campania-web-frontend
scripts/installa.sh            # chiede l'email per Let's Encrypt (oppure ACME_EMAIL=… scripts/installa.sh)
```

Lo script:

1. crea la rete `agesci-proxy`, se non c'è già;
2. crea `.env` da `.env.template`, con permessi 600 (un `.env` esistente non viene mai
   sovrascritto);
3. valida il Caddyfile, scarica l'immagine e avvia Caddy, poi attende che sia `healthy`;
4. installa la unit `agesci-campania-web-frontend.service`, che avvia Caddy al boot;
5. installa il timer `agesci-campania-web-frontend-backup.timer` (backup alle 02:00).

Se ai punti 4 e 5 compare «va installato da un amministratore», fai eseguire a un
amministratore i comandi `sudo bash -c '…'` stampati. Si possono rilanciare senza rischi.

Per controllare:

```bash
systemctl status agesci-campania-web-frontend
systemctl list-timers agesci-campania-web-frontend-backup.timer
docker compose logs -f caddy                                   # avvio, certificati, errori
docker compose exec caddy tail -f /var/log/caddy/accessi.log   # registro degli accessi
```

Il registro degli accessi sta nel volume `caddy_log`: un file al giorno (ruotato a mezzanotte,
ora del container, o oltre 50 MiB), compresso e cancellato da Caddy dopo 180 giorni. Contiene
gli indirizzi IP di chi visita, per questo **non** va nei backup. I log del container
(`docker compose logs`) sono limitati a 3 file da 10 MB.

### Variabili di `.env`

| Variabile | Obbligatoria | Significato |
|---|---|---|
| `ACME_EMAIL` | sì | email dell'account Let's Encrypt (avvisi sui certificati) |
| `ACME_CA` | no | directory ACME; commentata = Let's Encrypt produzione. Lo staging serve solo per le prove |
| `BACKUP_DIR` | no | cartella degli archivi di backup; commentata = `backups` (nel repo, esclusa da git) |
| `BACKUP_GIORNI` | no | giorni di conservazione degli archivi; commentata = 14 |

Le variabili facoltative vanno **commentate**, non lasciate vuote. Caddy usa il valore
predefinito solo se la variabile non è definita.

## Aggiornamento

```bash
cd /opt/agesci-campania-web-frontend
scripts/aggiorna.sh
```

Ogni commit su `main` arriva in produzione con questo comando. Lo script:

1. si ferma se ci sono modifiche locali;
2. esegue `git pull --ff-only` e poi si rilancia con la versione nuova;
3. si ferma se in `.env.template` ci sono variabili nuove che mancano in `.env`;
4. valida il Caddyfile **prima** di toccare il container in esecuzione;
5. aggiorna l'immagine se è cambiata e ricarica i siti senza interruzioni;
6. reinstalla unit e timer se sono cambiati (con lo stesso eventuale comando per
   l'amministratore).

## Backup

`scripts/backup.sh` crea `backups/agesci-campania-web-frontend-AAAAMMGG-HHMMSS.tar.gz`, che
contiene:

- `data.tar.gz`: il volume `caddy_data`, cioè certificati, chiavi private e account ACME;
- `env`: la copia di `.env`.

Il volume `caddy_config` non viene salvato perché Caddy lo rigenera. Il backup gira ogni notte
alle 02:00 come utente proprietario del repo; se il server era spento, parte all'avvio
successivo. Si può lanciare anche a mano, con Caddy in esecuzione: `scripts/backup.sh`.

L'archivio contiene **chiavi private**. È leggibile dal proprietario e dal gruppo della
cartella (`umask 027`), non dagli altri utenti. Se lo copi altrove, ad esempio su un NAS,
proteggilo allo stesso modo. Durante la scrittura il file ha un nome nascosto
(`.….parziale`): chi sincronizza la cartella deve escludere i file che iniziano con `.`.

Perché conviene ripristinarlo invece di ripartire da zero: senza backup Caddy chiede a Let's
Encrypt tutti i certificati insieme e con un account nuovo, e può superare i limiti di
emissione.

## Ripristino

Dalla cartella del repo, come `agesci`. Su un **server nuovo**: clona il repo, copia l'archivio
e **non** lanciare `scripts/installa.sh` prima di aver ripristinato il volume, altrimenti Caddy
chiede subito nuovi certificati.

```bash
cd /opt/agesci-campania-web-frontend
ARCHIVIO=backups/agesci-campania-web-frontend-AAAAMMGG-HHMMSS.tar.gz

mkdir -m 700 /tmp/ripristino && tar -xzf "$ARCHIVIO" -C /tmp/ripristino
install -m 600 /tmp/ripristino/env .env
docker network inspect agesci-proxy >/dev/null 2>&1 || docker network create agesci-proxy
docker compose stop caddy
# Container temporaneo con il volume caddy_data in /data: lo svuota e vi estrae il backup
docker compose run --rm --no-deps -T caddy \
    sh -c 'find /data -mindepth 1 -delete && tar -xzf - -C /data' < /tmp/ripristino/data.tar.gz
scripts/installa.sh
rm -rf /tmp/ripristino
```

Su un server già installato, `docker compose stop caddy` interrompe tutti i siti fino a quando
`installa.sh` non riavvia Caddy, cioè per meno di un minuto.

## Collegare un nuovo progetto

Vedi [`INTEGRAZIONE.md`](INTEGRAZIONE.md) § 4: il progetto si installa dopo questo, poi si
aggiunge il suo `caddy/sites/<progetto>.caddy` qui e si lancia `scripts/aggiorna.sh`.
