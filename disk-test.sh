#!/usr/bin/env bash
# M145 – Sensor «Disk-Belegung vmls4» testen
#
# Füllt die Disk / mit einer Testdatei bis zum gewünschten Prozentwert,
# damit der Alarm (Warning 80 % / Critical 90 %) ausgelöst wird.
#
#   bash disk-test.sh fill 92    Disk auf ca. 92 % füllen (Critical)
#   bash disk-test.sh fill 85    Disk auf ca. 85 % füllen (Warning)
#   bash disk-test.sh clean      Testdatei löschen, Alarm geht wieder weg
#   bash disk-test.sh status     aktuelle Belegung anzeigen
#
# Nach ca. 1 Minute steht der Alarm in Prometheus → Alerts auf "firing".
set -euo pipefail

DATEI="/var/tmp/m145-disktest.bin"
MAX=95   # Schutz: nie über 95 % füllen, sonst können Prometheus/Grafana nicht mehr schreiben

if [[ $EUID -eq 0 ]]; then SUDO=""; else SUDO="sudo"; fi

# gleiche Formel wie im Sensor: 100 * (1 - frei / gesamt)
belegung() { df --output=size,avail -B1 / | tail -1 | awk '{printf "%.1f", 100 * (1 - $2 / $1)}'; }

case "${1:-status}" in
  fill)
    ziel="${2:-92}"
    [[ $ziel =~ ^[0-9]+$ ]] || { echo "Ziel in Prozent angeben, z. B. 92"; exit 1; }
    (( ziel <= MAX )) || { echo "Höchstens $MAX % – sonst läuft die VM voll."; exit 1; }
    read -r groesse frei < <(df --output=size,avail -B1 / | tail -1)
    belegt=$(( groesse - frei ))
    noetig=$(( groesse * ziel / 100 - belegt ))
    if (( noetig <= 0 )); then
      echo "Disk ist schon bei $(belegung) % (≥ $ziel %). Nichts zu tun."; exit 0
    fi
    echo "Belegung jetzt: $(belegung) %  →  schreibe $(( noetig / 1024 / 1024 )) MiB nach $DATEI"
    $SUDO fallocate -l "$noetig" "$DATEI"
    echo "Belegung neu:   $(belegung) %"
    echo "In ca. 1 Minute: Prometheus → Alerts bzw. Grafana-Dashboard «Sensor – Disk-Belegung» prüfen."
    echo "Aufräumen:       bash disk-test.sh clean"
    ;;
  clean)
    if [[ -f $DATEI ]]; then $SUDO rm -f "$DATEI"; echo "Testdatei gelöscht."; else echo "Keine Testdatei vorhanden."; fi
    echo "Belegung: $(belegung) %  – der Alarm wechselt nach dem nächsten Abfragen auf inactive."
    ;;
  status)
    df -h /
    echo "Belegung wie im Sensor: $(belegung) %"
    if [[ -f $DATEI ]]; then echo "Testdatei vorhanden: $(du -h "$DATEI" | cut -f1)"; fi
    ;;
  *)
    echo "Aufruf: bash disk-test.sh fill <Prozent> | clean | status"; exit 1 ;;
esac
