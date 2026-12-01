Ziel: Prometheus und Grafana laufen auf vmls4, und die Werte von vmls4 (CPU, RAM, Disk, Netz) kommen in Prometheus an und sind in Grafana abfragbar.

## Voraussetzungen

- Docker ist auf vmls4 installiert (Anleitung „Docker auf vmls4 installieren“)
- IP-Adresse von vmls4, Zugang per SSH oder Konsole
- Git auf vmls4: `sudo apt-get install -y git`

Drei Container aus einer `docker-compose.yml`:

| Container | Port | Aufgabe |
|---|---|---|
| prometheus | 9090 | holt alle 15 s die Werte und speichert sie |
| grafana | 3000 | zeigt die Werte an, Prometheus ist schon als Datenquelle eingetragen |
| node-exporter | 9100 | liefert die Werte von vmls4 |

## 1. Dateien holen

```bash
git clone --filter=blob:none --sparse https://github.com/NoelAbgottspon/Schule.git
cd Schule
git sparse-checkout set M145
cd M145
```

## 2. Starten

```bash
cp .env.example .env && nano .env      # eigenes Grafana-Passwort
docker compose up -d
docker compose ps                      # drei Container "running"/"Up"
```

Nichts anzupassen: Prometheus erreicht den node-exporter als `host.docker.internal:9100`.

## 3. Daten von vmls4 prüfen

```bash
curl -s http://localhost:9100/metrics | grep node_cpu_seconds_total | head -3
```

Erwartet: drei Zeilen mit `node_cpu_seconds_total{cpu="0",mode="..."}`.

Im Browser `http://<IP-vmls4>:9090` → **Status → Target health**: beide Targets (`prometheus`, `vmls4`) **UP**.

| vmls4 ist DOWN | Lösung |
|---|---|
| `connection refused` | node-exporter läuft nicht: `docker compose logs node-exporter` |
| `context deadline exceeded` | ufw blockiert Docker → Host: `sudo ufw allow from 172.16.0.0/12 to any port 9100 proto tcp` |

## 4. In Grafana

1. `http://<IP-vmls4>:3000`, Benutzer `admin`, Passwort aus `.env`
2. **Connections → Data sources → Prometheus → Save & test**: „Successfully queried the Prometheus API“
3. **Explore**, Datenquelle Prometheus, Umschalter auf **Code**, Abfrage einfügen, **Run query**:

```text
100 * (1 - avg(rate(node_cpu_seconds_total{job="vmls4", mode="idle"}[2m])))
```

Ein Graph der CPU-Auslastung von vmls4 in Prozent erscheint.

Für den Meilenstein: Screenshot von Target health (UP) und vom Graph.

## Firewall

Nur falls ufw aktiv ist (`sudo ufw status`): `sudo ufw allow 3000,9090/tcp`

## Nützliche Befehle

```bash
docker compose logs -f prometheus     # Log ansehen
docker compose restart prometheus     # nach Änderung an prometheus/prometheus.yml
docker compose down                   # stoppen (Daten bleiben)
git pull && docker compose up -d      # neuen Stand holen
```
