# agesci-campania-web-frontend

![CI](https://img.shields.io/github/actions/workflow/status/AGESCI-Campania/agesci-campania-web-frontend/ci.yml?branch=main&label=CI)
![License](https://img.shields.io/badge/license-MIT-blue.svg)
![Caddy](https://img.shields.io/badge/Caddy-2.11-1F88C0.svg)
![Let's Encrypt](https://img.shields.io/badge/TLS-Let's%20Encrypt-003A70.svg)
![Docker Compose](https://img.shields.io/badge/deploy-Docker%20Compose-2496ED.svg)
[![Linee guida](https://img.shields.io/badge/linee%20guida-v2.6-6F2C91.svg)](https://github.com/AGESCI-Campania/agesci-campania-linee-guida)

Reverse proxy unico ([Caddy](https://caddyserver.com)) per le piattaforme web di AGESCI
Campania su `*.agescicampania.net`: termina HTTPS con certificati Let's Encrypt automatici e
inoltra il traffico ai progetti (Sestante, Plancia, …) tramite la rete Docker `agesci-proxy`.

## Struttura

| Percorso | Contenuto |
|---|---|
| `docker-compose.yml` | Servizio Caddy (versione fissata), rete esterna `agesci-proxy` |
| `caddy/Caddyfile` | Opzioni globali (ACME) e snippet `comune` |
| `caddy/sites/*.caddy` | Un file per piattaforma |
| `scripts/installa.sh` | Prima installazione: rete, `.env`, avvio, unit systemd |
| `scripts/aggiorna.sh` | `git pull`, validazione, aggiornamento immagine, reload senza downtime |
| `scripts/backup.sh` | Backup notturno di `caddy_data` (certificati) e `.env` |
| `scripts/_comune.sh` | Funzioni condivise: **copia identica** in tutti i progetti |
| `.github/workflows/ci.yml` | CI: shellcheck, bit eseguibili, compose, validazione e formato del Caddyfile |
| `.github/dependabot.yml` | Pull request automatiche per nuove versioni dell'immagine di Caddy e delle action |
| `docs/INTEGRAZIONE.md` | **Regole per collegare un progetto** (da dare agli agenti degli altri repo) |
| `docs/installazione.md` | Installazione, aggiornamento, backup e ripristino sul server |
| `CHANGELOG.md` | Modifiche per versione |

## Installazione sul server

Da eseguire per primo, prima di qualunque altro progetto, come utente `agesci`:

```bash
git clone https://github.com/AGESCI-Campania/agesci-campania-web-frontend.git /opt/agesci-campania-web-frontend
/opt/agesci-campania-web-frontend/scripts/installa.sh
```

Aggiornamento: `/opt/agesci-campania-web-frontend/scripts/aggiorna.sh`. Prerequisiti, unit
systemd, backup e ripristino: [`docs/installazione.md`](docs/installazione.md).

## Collegare un nuovo progetto

Vedi [`docs/INTEGRAZIONE.md`](docs/INTEGRAZIONE.md). Per farlo leggere a un agente Claude
Code che lavora in un altro repo, indicargli questo URL:

<https://raw.githubusercontent.com/AGESCI-Campania/agesci-campania-web-frontend/main/docs/INTEGRAZIONE.md>

## Licenza

MIT © Andrea Bruno
