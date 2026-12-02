#!/usr/bin/env bash
# M145 – Docker interaktiv installieren und auf Wunsch den Monitoring-Stack starten
# (Prometheus, Grafana, node-exporter aus der docker-compose.yml daneben).
#
# Für Ubuntu 22.04/24.04 und Debian 12/13, 64 Bit, Benutzer mit sudo.
# Aufruf im Repo:  bash install-docker.sh
set -euo pipefail

VERZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

gruen() { printf '\033[32m%s\033[0m\n' "$*"; }
gelb()  { printf '\033[33m%s\033[0m\n' "$*"; }
rot()   { printf '\033[31m%s\033[0m\n' "$*" >&2; }
schritt() { printf '\n\033[1m== %s ==\033[0m\n' "$*"; }

# frage "Text" J|N  -> 0 bei Ja, 1 bei Nein; Enter nimmt die Vorgabe
frage() {
  local text="$1" vorgabe="${2:-J}" hinweis antwort
  [[ $vorgabe == J ]] && hinweis="[J/n]" || hinweis="[j/N]"
  while true; do
    read -r -p "$text $hinweis " antwort </dev/tty || antwort=""
    antwort="${antwort:-$vorgabe}"
    case "${antwort,,}" in
      j|ja|y|yes) return 0 ;;
      n|nein|no)  return 1 ;;
      *) echo "Bitte j oder n eingeben." ;;
    esac
  done
}

# ---------------------------------------------------------------- Vorprüfung
if [[ $EUID -eq 0 ]]; then
  SUDO=""
  BENUTZER="${SUDO_USER:-}"
else
  command -v sudo >/dev/null || { rot "sudo fehlt – als root ausführen oder sudo installieren."; exit 1; }
  SUDO="sudo"
  BENUTZER="$USER"
fi

[[ -r /etc/os-release ]] || { rot "/etc/os-release fehlt – unbekanntes System."; exit 1; }
. /etc/os-release
case "$ID" in
  ubuntu|debian) ;;
  *) rot "Nur Ubuntu und Debian werden unterstützt (gefunden: ${PRETTY_NAME:-$ID})."; exit 1 ;;
esac
CODENAME="${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
[[ -n $CODENAME ]] || { rot "Codename der Version nicht gefunden."; exit 1; }

echo "M145 – Docker-Installation"
echo "System:   ${PRETTY_NAME}"
echo "Benutzer: ${BENUTZER:-root}"
[[ -n $SUDO ]] && { echo; echo "Für die Installation wird das sudo-Passwort gebraucht."; $SUDO -v; }

# ---------------------------------------------------------------- Docker
installieren=true
if command -v docker >/dev/null && docker compose version >/dev/null 2>&1; then
  gelb "Docker ist schon installiert: $(docker --version)"
  frage "Trotzdem neu installieren bzw. aktualisieren?" N || installieren=false
elif ! frage "Docker jetzt installieren?" J; then
  installieren=false
  gelb "Docker wird nicht installiert."
fi

if $installieren; then
  schritt "Alte oder fremde Docker-Pakete entfernen"
  alte=()
  for p in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
    dpkg -s "$p" >/dev/null 2>&1 && alte+=("$p")
  done
  if ((${#alte[@]})); then
    echo "Gefunden: ${alte[*]}"
    if frage "Diese Pakete entfernen (nötig für das offizielle Docker)?" J; then
      $SUDO apt-get remove -y "${alte[@]}"
    else
      rot "Abgebrochen – mit diesen Paketen lässt sich docker-ce nicht installieren."; exit 1
    fi
  else
    echo "Keine gefunden."
  fi

  schritt "Paketquelle von Docker einrichten"
  $SUDO apt-get update
  $SUDO apt-get install -y ca-certificates curl git
  $SUDO install -m 0755 -d /etc/apt/keyrings
  $SUDO curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
  $SUDO chmod a+r /etc/apt/keyrings/docker.asc
  $SUDO tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/$ID
Suites: $CODENAME
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF

  schritt "Docker installieren"
  $SUDO apt-get update
  $SUDO apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  $SUDO systemctl enable --now docker containerd

  if [[ -n $BENUTZER && $BENUTZER != root ]]; then
    schritt "Benutzer $BENUTZER in die Gruppe docker"
    $SUDO usermod -aG docker "$BENUTZER"
    echo "Gilt erst nach dem nächsten Anmelden (docker ohne sudo)."
  fi

  schritt "Test"
  test_aus="$($SUDO docker run --rm hello-world 2>&1)" || true
  grep -m1 "Hello from Docker" <<<"$test_aus" || { rot "hello-world lief nicht:"; echo "$test_aus"; exit 1; }
  $SUDO docker compose version
  gruen "Docker läuft."
fi

command -v docker >/dev/null || { gelb "Ohne Docker kein Start der Container. Fertig."; exit 0; }

# ---------------------------------------------------------------- Container
echo
if ! frage "Container (Prometheus, Grafana, node-exporter) jetzt starten?" J; then
  echo
  echo "Später starten:  cd $VERZ && docker compose up -d"
  exit 0
fi

[[ -f $VERZ/docker-compose.yml ]] || { rot "docker-compose.yml nicht gefunden in $VERZ."; exit 1; }
cd "$VERZ"

# docker ohne sudo nur, wenn die Gruppe in dieser Sitzung schon gilt
if docker info >/dev/null 2>&1; then DOCKER="docker"; else DOCKER="$SUDO docker"; fi

schritt "Grafana-Passwort"
neu=true
if [[ -f .env ]] && grep -q '^GRAFANA_PASSWORT=' .env; then
  frage "In .env ist schon ein Grafana-Passwort gesetzt. Behalten?" J && neu=false
fi
if $neu; then
  while true; do
    read -r -s -p "Passwort für Grafana-Benutzer admin (Enter = admin): " pw1 </dev/tty; echo
    [[ -z $pw1 ]] && break
    read -r -s -p "Wiederholen: " pw2 </dev/tty; echo
    [[ $pw1 == "$pw2" ]] && break
    rot "Nicht gleich, nochmals."
  done
  if [[ -n $pw1 ]]; then
    touch .env && chmod 600 .env
    grep -v '^GRAFANA_PASSWORT=' .env > .env.neu || true
    printf 'GRAFANA_PASSWORT=%s\n' "$pw1" >> .env.neu
    mv .env.neu .env && chmod 600 .env
    echo "In .env gespeichert."
  else
    gelb "Ohne eigenes Passwort gilt admin/admin – Grafana fragt beim ersten Anmelden nach einem neuen."
  fi
  echo "Hinweis: Das Passwort gilt nur beim allerersten Start von Grafana; danach in Grafana selbst ändern."
fi

schritt "Container starten"
$DOCKER compose pull
$DOCKER compose up -d

echo -n "Warte auf Prometheus und Grafana "
bereit=false
for _ in $(seq 1 30); do
  if curl -fs http://localhost:9090/-/ready >/dev/null && curl -fs http://localhost:3000/api/health >/dev/null; then
    bereit=true; break
  fi
  echo -n "."; sleep 2
done
echo
$DOCKER compose ps

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"; IP="${IP:-<IP>}"
if $bereit; then gruen "Alles läuft."; else gelb "Noch nicht bereit – mit '$DOCKER compose logs' nachsehen."; fi
cat <<EOF

  Prometheus: http://$IP:9090   (Status → Target health)
  Grafana:    http://$IP:3000   (Benutzer admin, Dashboards → Ordner M145)

vmwp1/vmwp2 bleiben DOWN, bis dort windows_exporter (Port 9182) läuft.
EOF
[[ $DOCKER != docker ]] && gelb "Ab- und wieder anmelden, dann geht docker ohne sudo."
exit 0
