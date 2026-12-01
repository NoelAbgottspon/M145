# M145 – Netzwerk betreiben und erweitern

LB2: Monitoring mit Prometheus & Grafana. Umgebung: vmwp1, vmwp2, vmls4, vmlf1, NAS, Drucker.
Stand: Docker, Prometheus und Grafana laufen auf vmls4, die Daten von vmls4 kommen an.

| Datei | Inhalt |
|---|---|
| [DOCKER-INSTALLATION.md](DOCKER-INSTALLATION.md) | Docker auf vmls4 installieren |
| [ANLEITUNG.md](ANLEITUNG.md) | Prometheus und Grafana auf vmls4 starten und prüfen |
| [docker-compose.yml](docker-compose.yml) | Prometheus (9090), Grafana (3000), node-exporter (9100) |
| [prometheus/prometheus.yml](prometheus/prometheus.yml) | Targets |
| [grafana/provisioning/datasources/prometheus.yml](grafana/provisioning/datasources/prometheus.yml) | Prometheus als Datenquelle |

Auf vmls4: siehe ANLEITUNG.md, Schritt 1.
