# Anleitung 1 – vmls4: Docker und Monitoring-Stack

Ziel: Auf vmls4 laufen Prometheus, Grafana, Alertmanager, snmp-exporter und
node-exporter. Die Werte von vmls4 selbst kommen in Grafana an.

## Voraussetzungen

- vmls4 mit Ubuntu 22.04/24.04 oder Debian 12/13, 64 Bit
- Benutzer mit `sudo`, Zugang per SSH oder Konsole
- Internet (Docker-Paketquelle, Docker Hub)

## 1. Docker installieren

```bash
for p in docker.io docker-doc docker-compose podman-docker containerd runc; do sudo apt-get remove -y $p; done
sudo apt-get update
sudo apt-get install -y ca-certificates curl git
sudo install -m 0755 -d /etc/apt/keyrings
. /etc/os-release
sudo curl -fsSL https://download.docker.com/linux/$ID/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources > /dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/$ID
Suites: ${UBUNTU_CODENAME:-$VERSION_CODENAME}
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
sudo systemctl enable --now docker containerd
```

**Ab- und wieder anmelden**, dann prüfen:

```bash
docker run --rm hello-world     # "Hello from Docker!"
docker compose version
```

## 2. Repo holen

Das Repo ist privat. Beim Klonen über HTTPS fragt Git nach Benutzer und
Passwort: als Passwort einen **Personal Access Token** von GitHub eingeben
(GitHub → Settings → Developer settings → Tokens, Recht „Contents: Read“).

```bash
git clone https://github.com/NoelAbgottspon/M145.git
cd M145
```

## 3. Starten

```bash
echo "GRAFANA_PASSWORT=<eigenes Passwort>" > .env   # ohne .env: admin
docker compose up -d
docker compose ps
```

Erwartet: fünf Container **Up**: prometheus, grafana, alertmanager,
snmp-exporter, node-exporter.

## 4. Prüfen

```bash
curl -s http://localhost:9100/metrics | grep node_cpu_seconds_total | head -3
```

Im Browser:

| Adresse | Erwartet |
|---|---|
| `http://<IP-vmls4>:9090` → Status → Target health | `prometheus` und `vmls4` **UP**; vmwp1/vmwp2/drucker/nas noch DOWN, bis die Anleitungen 2–4 gemacht sind |
| `http://<IP-vmls4>:9090/alerts` | Regeln geladen; „NichtErreichbar“ feuert für die noch fehlenden Geräte |
| `http://<IP-vmls4>:9093` | Alertmanager mit denselben Alarmen |
| `http://<IP-vmls4>:3000` | Grafana, Benutzer `admin`, Passwort aus `.env`; Dashboards → Ordner **M145** |

Ein erster Graph von Hand: Grafana → **Explore** → Datenquelle Prometheus →
**Code**:

```text
100 * (1 - avg(rate(node_cpu_seconds_total{job="vmls4", mode="idle"}[2m])))
```

## Firewall auf vmls4

Nur falls ufw aktiv ist (`sudo ufw status`):

```bash
sudo ufw allow 3000,9090,9093/tcp
sudo ufw allow from 172.16.0.0/12 to any port 9100 proto tcp   # Container → node-exporter
```

## Probleme

| Meldung | Lösung |
|---|---|
| `permission denied … docker.sock` | `usermod` gemacht, aber nicht neu angemeldet |
| `container name "/prometheus" is already in use` | alter Stack läuft noch: im alten Ordner `docker compose down` |
| vmls4 **DOWN**, `context deadline exceeded` | ufw blockiert Docker → Host, Regel oben |
| `port is already allocated` | Port belegt: `sudo ss -tlnp` |
| Download der Images bricht ab | Schul-Proxy; Images zu Hause mit `docker save` holen (siehe unten) |

## Images ohne Internet auf der VM

Zu Hause (Rechner mit Docker, amd64):

```bash
docker compose pull
docker save $(docker compose config --images) -o m145-images.tar
```

Auf vmls4: `docker load -i m145-images.tar`, dann `docker compose up -d`.

## Nützliche Befehle

```bash
docker compose logs -f prometheus      # Log
docker compose restart prometheus      # nach Änderung an prometheus/*.yml
docker compose down                    # stoppen, Messwerte bleiben
git pull && docker compose up -d       # neuen Stand holen
```
