#!/usr/bin/env bash
# M145 – Konfiguration von Prometheus und Grafana sichern
#
# Legt einen Ordner mit Datum und Uhrzeit an, z. B. backup/2026-12-10_0915/,
# kopiert die wichtigsten Dateien aus den laufenden Containern hinein
# und packt alles zusätzlich in ein .tar.gz.
#
# Aufruf im Repo:  bash backup.sh
# Vorher in VMware Workstation einen Snapshot von vmls4 setzen!
#
# Wiederherstellen (Beispiel grafana.db):
#   docker compose stop grafana
#   docker cp backup/<DATUM>/grafana.db grafana:/var/lib/grafana/grafana.db
#   docker compose start grafana
set -euo pipefail

VERZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$VERZ"

if docker info >/dev/null 2>&1; then DOCKER="docker"; else DOCKER="sudo docker"; fi

STEMPEL="$(date +%Y-%m-%d_%H%M)"
ZIEL="backup/$STEMPEL"
mkdir -p "$ZIEL"

echo "Sicherung nach $ZIEL"

# Konfiguration von Prometheus (prometheus.yml + alerts.yml) aus dem Container
$DOCKER cp prometheus:/etc/prometheus "$ZIEL/prometheus"
echo "  ok  prometheus/ (prometheus.yml, alerts.yml)"

# Datenbank von Grafana (Benutzer, Einstellungen, Dashboards, Alarme)
$DOCKER cp grafana:/var/lib/grafana/grafana.db "$ZIEL/grafana.db"
echo "  ok  grafana.db"

# Provisioning von Grafana (Datenquelle, Dashboards als JSON)
$DOCKER cp grafana:/etc/grafana/provisioning "$ZIEL/grafana-provisioning"
echo "  ok  grafana-provisioning/"

# Compose-Datei und .env (Passwort!) aus dem Repo-Ordner
cp docker-compose.yml "$ZIEL/"
[[ -f .env ]] && cp .env "$ZIEL/" && chmod 600 "$ZIEL/.env" && echo "  ok  .env"
echo "  ok  docker-compose.yml"

# Alles in ein Archiv packen
tar -czf "backup/m145-backup_$STEMPEL.tar.gz" -C backup "$STEMPEL"

echo
ls -l "$ZIEL"
echo
echo "Archiv: backup/m145-backup_$STEMPEL.tar.gz ($(du -h "backup/m145-backup_$STEMPEL.tar.gz" | cut -f1))"
echo
echo "Tipp: Archiv auch ausserhalb der VM ablegen, z. B. vom Windows-PC aus:"
echo "  scp <benutzer>@$(hostname -I 2>/dev/null | awk '{print $1}'):$VERZ/backup/m145-backup_$STEMPEL.tar.gz ."
echo "Achtung: Das Archiv enthält grafana.db und .env – nicht ins öffentliche GitHub-Repo!"
