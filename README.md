# M145 – Netzwerk betreiben und erweitern

LB2: Monitoring-Tool evaluieren, Prometheus & Grafana. Stand: Basisinstallation mit dem ersten Sensor (CPU von vmls4).

| Datei | Inhalt |
|---|---|
| [DOCKER-INSTALLATION.md](DOCKER-INSTALLATION.md) | Docker auf der Monitor-VM installieren |
| [ANLEITUNG.md](ANLEITUNG.md) | Prometheus und Grafana starten, node_exporter auf vmls4, erster Sensor |
| [docker-compose.yml](docker-compose.yml) | Prometheus (9090) und Grafana (3000) |
| [prometheus/prometheus.yml](prometheus/prometheus.yml) | Targets, hier die IP von vmls4 eintragen |
| [vmls4/vmls4-node-exporter.sh](vmls4/vmls4-node-exporter.sh) | Installiert den node_exporter auf vmls4 |

Auf der Monitor-VM: `git clone https://github.com/NoelAbgottspon/Schule.git && cd Schule/M145`
