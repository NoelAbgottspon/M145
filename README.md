# M145 – Prometheus & Grafana (M145 AG)

Monitoring für vmwp1, vmwp2, vmls4, Schuldrucker und Schul-NAS.
Alles läuft als Docker-Container auf **vmls4 (192.168.210.60)**.

| System | IP | Exporter / Port |
|---|---|---|
| vmls4 | 192.168.210.60 | Prometheus 9090, Grafana 3000, node-exporter 9100, snmp-exporter 9116 |
| vmwp1 | 192.168.210.10 | windows_exporter 9182 |
| vmwp2 | 192.168.210.11 | windows_exporter 9182 |
| Drucker | TODO | SNMP (über snmp-exporter) |
| NAS | TODO | SNMP (über snmp-exporter) |

## Dateien

| Datei | Inhalt |
|---|---|
| `docker-compose.yml` | Container: prometheus, grafana, node-exporter, snmp-exporter |
| `prometheus/prometheus.yml` | Targets (was abgefragt wird) |
| `prometheus/alerts.yml` | Sensoren mit Schwellenwerten Warning/Critical |
| `grafana/datasources/` | Prometheus als Datenquelle |
| `grafana/dashboards/` | Dashboards vmls4, vmwp1, vmwp2, Sensor – Disk-Belegung |
| `install-docker.sh` | Docker installieren und Container starten |
| `install-windows-exporter.ps1` | windows_exporter auf den PCs installieren |
| `backup.sh` | Konfiguration mit Datum sichern |
| `disk-test.sh` | Disk füllen, um den Alarm auszulösen |

## 1. Update auf vmls4 einspielen

```bash
# vorher: VMware-Snapshot von vmls4!
cd /root/M145
git pull
docker compose exec prometheus promtool check config /etc/prometheus/prometheus.yml
docker compose up -d          # startet den neuen snmp-exporter
docker compose restart prometheus grafana
docker compose ps             # vier Container "Up"
```

## 2. Sensor «Disk-Belegung vmls4»

| | Schwelle | Alarm |
|---|---|---|
| Warning | > 80 % | `DiskVmls4Warning` nach 1 Minute |
| Critical | > 90 % | `DiskVmls4Critical` nach 1 Minute |

Formel: `100 * (1 - node_filesystem_avail_bytes / node_filesystem_size_bytes)` für `/`.

Ablauf des Alarms: **inactive** (grün) → Schwelle überschritten → **pending** (gelb, wartet 1 Minute) → **firing** (rot).

Anzeigen:
- Prometheus: http://192.168.210.60:9090 → **Alerts**
- Grafana: **Alerting → Alert rules** (Bereich «Data source-managed»)
- Grafana: Dashboard **M145 → Sensor – Disk-Belegung**

Überschreitung vorführen:

```bash
bash disk-test.sh status      # aktuelle Belegung
bash disk-test.sh fill 92     # über Critical füllen
# ca. 1–2 Minuten warten → Alarm "firing", Screenshot
bash disk-test.sh clean       # Testdatei löschen → Alarm geht weg
```

Weitere Regeln in `alerts.yml`: System nicht erreichbar (`up == 0`), Disk C: der PCs, CPU vmls4, Toner des Druckers.

## 3. Templates

**a) Fertiges Dashboard-Template importieren**
1. Grafana → **Dashboards → New → Import**
2. ID **1860** (Node Exporter Full) eingeben → **Load**
3. Datenquelle **Prometheus** wählen → **Import**
4. Für Windows gleich mit einem windows_exporter-Dashboard von grafana.com/grafana/dashboards (nach «windows exporter» suchen).

**b) Template-Variablen**
Das Dashboard «Sensor – Disk-Belegung» nutzt die Variablen `$system` und `$mountpoint`.
Oben im Dashboard System und Laufwerk wählen; dieselben Panels zeigen dann ein anderes Gerät.

## 4. Drucker und NAS (SNMP)

1. In `prometheus/prometheus.yml` bei den Jobs `drucker` und `nas` die IP eintragen (TODO).
2. Modul für das NAS wählen: Synology → `synology` (Vorgabe). Andere Hersteller: passendes Modul unter http://192.168.210.60:9116/config suchen.
3. Vorher testen, ob das Gerät antwortet:
   ```bash
   curl "http://localhost:9116/snmp?target=<IP-Drucker>&module=printer_mib&auth=public_v2" | grep prtMarkerSupplies
   curl "http://localhost:9116/snmp?target=<IP-NAS>&module=synology&auth=public_v2" | head
   ```
   Kommt nichts: SNMP auf dem Gerät aktiv? Community `public`? Sonst eigene Auth in einer snmp.yml.
4. `docker compose restart prometheus` → Targets `drucker` und `nas` stehen auf UP.

## 5. Sichern

```bash
# 1. VMware: VM → Snapshot → Take Snapshot, Name z. B. "MS3_2026-12-10"
# 2. Konfiguration sichern:
bash backup.sh
```

Legt `backup/<Datum_Uhrzeit>/` und ein `.tar.gz` an (prometheus/, grafana.db, Provisioning, docker-compose.yml, .env).
Das Archiv per `scp` auch ausserhalb der VM ablegen. Nicht ins öffentliche Repo (steht in `.gitignore`).
