Ziel (Meilenstein 2): Prometheus und Grafana laufen auf der Monitor-VM, und der erste Sensor (CPU-Auslastung von vmls4) ist in Grafana als Graph sichtbar.

## Voraussetzungen

- Docker ist auf der Monitor-VM installiert (Anleitung „Docker auf der Monitor-VM installieren“)
- IP-Adressen von Monitor-VM und vmls4, SSH-Zugang auf beide
- Das ZIP `M145-prometheus-grafana.zip` aus dem Ordner „Setup Prometheus & Grafana“

Inhalt des ZIP:

```text
M145-prometheus-grafana/
├── docker-compose.yml                     Prometheus + Grafana
├── .env.example                           Grafana-Passwort
├── prometheus/prometheus.yml              Targets (hier die IP von vmls4 eintragen)
├── grafana/provisioning/datasources/      Prometheus als Datenquelle
└── vmls4/vmls4-node-exporter.sh           Installiert den Sensor auf vmls4
```

## 1. node_exporter auf vmls4

Der node_exporter liefert die Werte von vmls4 (CPU, RAM, Disk) auf Port 9100.

```bash
scp M145-prometheus-grafana/vmls4/vmls4-node-exporter.sh <benutzer>@<IP-vmls4>:~
ssh <benutzer>@<IP-vmls4>
sudo sh vmls4-node-exporter.sh
curl -s http://localhost:9100/metrics | grep node_cpu_seconds_total | head -3
```

Erwartet: drei Zeilen mit `node_cpu_seconds_total{cpu="0",mode="..."}`.

## 2. Prometheus und Grafana auf der Monitor-VM

```bash
scp M145-prometheus-grafana.zip <benutzer>@<IP-Monitor-VM>:~
ssh <benutzer>@<IP-Monitor-VM>
sudo apt-get install -y unzip
unzip M145-prometheus-grafana.zip && cd M145-prometheus-grafana
cp .env.example .env && nano .env              # eigenes Grafana-Passwort
nano prometheus/prometheus.yml                 # 192.168.X.X durch die IP von vmls4 ersetzen
docker compose up -d
docker compose ps                              # beide "running"
```

## 3. Target prüfen

Im Browser `http://<IP-Monitor-VM>:9090` → **Status → Target health**.
Beide Targets (`prometheus`, `vmls4`) müssen **UP** sein.

| vmls4 ist DOWN | Lösung |
|---|---|
| `connection refused` | node_exporter läuft nicht: auf vmls4 `systemctl status prometheus-node-exporter` |
| `context deadline exceeded` | Firewall auf vmls4: `sudo ufw allow from <IP-Monitor-VM> to any port 9100 proto tcp` |
| falsche IP | `prometheus/prometheus.yml` korrigieren, `docker compose restart prometheus` |

## 4. Erster Sensor: CPU-Auslastung vmls4

In Prometheus unter **Query** eingeben und **Execute**, dann Reiter **Graph**:

```text
100 * (1 - avg(rate(node_cpu_seconds_total{job="vmls4", mode="idle"}[2m])))
```

Bedeutung: Anteil der Zeit, in der die CPU *nicht* untätig war, gemittelt über alle Kerne, in Prozent.

## 5. Sensor in Grafana

1. `http://<IP-Monitor-VM>:3000`, Benutzer `admin`, Passwort aus `.env`
2. **Connections → Data sources → Prometheus → Save & test**: „Successfully queried the Prometheus API“
3. **Dashboards → New → New dashboard → Add visualization → Prometheus**
4. Unten im Feld die Abfrage aus Schritt 4 einfügen (Umschalter auf **Code**), **Run queries**
5. Rechts: Titel „CPU vmls4“, Standard options → Unit **Percent (0-100)**, Min 0, Max 100
6. **Save dashboard**, Name „M145“

Für den Meilenstein: Screenshot von Target health (UP) und vom Graph.

## Nützliche Befehle

```bash
docker compose logs -f prometheus     # Log ansehen
docker compose restart prometheus     # nach Änderung an prometheus.yml
docker compose down                   # stoppen (Daten bleiben)
```
