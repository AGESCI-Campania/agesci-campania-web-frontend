#!/usr/bin/env bash
# Backup del reverse proxy in un unico archivio: il contenuto del volume caddy_data
# (data.tar.gz: certificati, chiavi private e account ACME) e .env (salvato come env).
# Il volume caddy_config non si salva: Caddy lo rigenera.
# Eseguito ogni notte dal timer systemd agesci-campania-web-frontend-backup.timer;
# si può lanciare anche a mano (Caddy deve essere in esecuzione).
#
# Ripristino, dalla cartella del repo (ARCHIVIO = percorso dell'archivio da ripristinare):
#   mkdir -m 700 /tmp/ripristino && tar -xzf ARCHIVIO -C /tmp/ripristino
#   install -m 600 /tmp/ripristino/env .env
#   docker network inspect agesci-proxy >/dev/null 2>&1 || docker network create agesci-proxy
#   docker compose stop caddy
#   docker compose run --rm --no-deps -T caddy \
#       sh -c 'find /data -mindepth 1 -delete && tar -xzf - -C /data' < /tmp/ripristino/data.tar.gz
#   scripts/installa.sh
#   rm -rf /tmp/ripristino
#
# Uso:  scripts/backup.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/_comune.sh

richiedi_comandi docker tar gzip
[[ -f .env ]] || errore ".env mancante: il reverse proxy non è installato in $(pwd -P)."

dest="$(leggi_var BACKUP_DIR)"; dest="${dest:-backups}"
giorni="$(leggi_var BACKUP_GIORNI)"; giorni="${giorni:-14}"
[[ "$giorni" =~ ^[0-9]+$ ]] || errore "BACKUP_GIORNI non valido: $giorni"

[[ -n "$(docker compose ps -q --status running caddy)" ]] \
	|| errore "Il container caddy non è in esecuzione: avviarlo con docker compose up -d"

# Archivi leggibili dal gruppo della cartella (es. l'utente del NAS che li scarica), non da altri
umask 027
mkdir -p "$dest"

prefisso="agesci-campania-web-frontend"
nome="$prefisso-$(date +%Y%m%d-%H%M%S).tar.gz"
lavoro="$(mktemp -d)"
trap 'rm -rf "$lavoro"' EXIT

info "Salvo il volume caddy_data."
docker compose exec -T caddy tar -czf - -C /data . > "$lavoro/data.tar.gz"
[[ -s "$lavoro/data.tar.gz" ]] || errore "Archivio di caddy_data vuoto."
cp .env "$lavoro/env"

info "Creo l'archivio $dest/$nome"
# Scritto con un nome nascosto e rinominato alla fine: chi sincronizza la cartella non vede
# mai un archivio a metà (escludere i file che iniziano con "." dalla sincronizzazione)
tar -czf "$dest/.$nome.parziale" -C "$lavoro" data.tar.gz env
mv "$dest/.$nome.parziale" "$dest/$nome"

# Rotazione: solo gli archivi di questo script
find "$dest" -maxdepth 1 -name "$prefisso-*.tar.gz" -mtime "+$giorni" -delete
find "$dest" -maxdepth 1 -name ".$prefisso-*.parziale" -mmin +120 -delete

info "Backup completato: $dest/$nome ($(du -h "$dest/$nome" | cut -f1))."
