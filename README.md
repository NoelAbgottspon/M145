# M145 – Monitoring mit Prometheus & Grafana

LB2 M145: Die M145 AG überwacht ihre beiden PCs (vmwp1, vmwp2), den Linux-Server
(vmls4), den Schuldrucker (Toner, Papier) und das Schul-NAS (Disk, CPU).
Alles läuft als Docker Compose auf **vmls4**.

## Aufbau

| Gerät | Liefert die Werte | Protokoll / Port | Anleitung |
|---|---|---|---|
| vmls4 (Linux, Monitor-VM) | node-exporter (Container) | HTTP 9100 | [1 – vmls4](ANLEITUNG-1-vmls4.md) |
| vmwp1, vmwp2 (Windows) | windows_exporter (Dienst) | HTTP 9182 | [2 – Windows](ANLEITUNG-2-vmwp1-vmwp2.md) |
| Schuldrucker | SNMP-Agent im Drucker → snmp-exporter | SNMP UDP 161 | [3 – Drucker](ANLEITUNG-3-Drucker.md) |
| Schul-NAS | SNMP-Agent im NAS → snmp-exporter | SNMP UDP 161 | [4 – NAS](ANLEITUNG-4-NAS.md) |
| alle | Schwellenwerte, Alarme, Demo | – | [5 – Alarme](ANLEITUNG-5-Alarme.md) |

```
vmwp1/vmwp2 :9182 ─┐
vmls4       :9100 ─┼──► Prometheus :9090 ──► Grafana :3000 (Dashboards)
Drucker, NAS :161 ─► snmp-exporter :9116 ─┘      │
                                                └──► Alertmanager :9093 (Alarme)
```

Prometheus **holt** die Werte alle 15 s (Pull) und speichert sie 30 Tage.
Drucker und NAS sprechen kein Prometheus. Der snmp-exporter fragt sie per SNMP
und übersetzt die Antwort.

## Reihenfolge

1. vmls4: Docker, dann den Stack starten (Anleitung 1). Danach laufen Prometheus,
   Grafana, Alertmanager, snmp-exporter und node-exporter.
2. vmwp1 und vmwp2: windows_exporter installieren (Anleitung 2)
3. Drucker und NAS: IP und SNMP-Community holen, eintragen (Anleitungen 3 und 4)
4. Schwellenwerte zeigen und auslösen (Anleitung 5)

## Dateien

| Datei | Inhalt |
|---|---|
| `docker-compose.yml` | die fünf Container |
| `prometheus/prometheus.yml` | was Prometheus abfragt (Targets) |
| `prometheus/regeln.yml` | Schwellenwerte Warning/Critical, Umrechnung in % |
| `alertmanager/alertmanager.yml` | wohin Alarme gehen (Oberfläche, optional Mail) |
| `snmp/snmp.yml` | welche SNMP-OIDs bei Drucker und NAS gelesen werden |
| `grafana/datasources/` | Prometheus als Datenquelle |
| `grafana/dashboards/` | Dashboards, beim Start geladen (Ordner „M145“) |

## Dashboards (Grafana, Ordner M145)

| Dashboard | Inhalt |
|---|---|
| Übersicht M145 | alle Geräte erreichbar?, aktive Alarme, CPU/RAM/Disk/Toner/Papier aller Geräte |
| vmls4 – Linux | CPU, RAM, Disk, Netz, Last |
| Windows – $vm | **Vorlage** für vmwp1 und vmwp2: oben links die VM wählen |
| Drucker – Toner und Papier | Stand je Toner und Fach, Verlauf, Druckerstatus |
| NAS – Disk und CPU | CPU, RAM, Belegung je Volume, Netz |

## Schwellenwerte

| Wert | Warning | Critical | muss so lange anliegen |
|---|---|---|---|
| Gerät erreichbar | – | antwortet nicht | 1 min |
| CPU | > 80 % | > 90 % | 5 min |
| RAM | > 80 % | > 90 % | 5 min |
| Disk | > 80 % | > 90 % | 2 min |
| Toner | < 20 % | < 10 % | 5 min |
| Papier | < 25 % | Fach leer | 5 min |

In Grafana gleiche Farben: grün, orange (Warning), rot (Critical).

## Konfiguration sichern

Die ganze Konfiguration liegt in diesem Repo. Gesichert ist, was committet ist:

```bash
git add -A && git commit -m "M145: …" && git push
```

Ein in Grafana geändertes Dashboard: **Share → Export → Save to file**, die
Datei unter `grafana/dashboards/` ersetzen, committen. Sonst setzt ein Neustart
es auf den Stand der Datei zurück.

Neu aufsetzen auf einer leeren VM: Anleitung 1, `docker compose up -d` – fertig.
Die gesammelten Messwerte (Volumes `prometheus-daten`, `grafana-daten`) sind
nicht im Repo, sie entstehen neu.
