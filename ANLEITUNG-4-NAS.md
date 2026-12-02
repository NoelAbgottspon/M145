# Anleitung 4 – Schul-NAS: Disk und CPU über SNMP

Ziel: freier Platz je Volume, CPU- und RAM-Auslastung des Schul-NAS in
Grafana, mit Alarm bei voller Disk oder hoher CPU.

## So funktioniert es

Wie beim Drucker: Auf dem NAS installiert man nichts, man schaltet den
eingebauten **SNMP-Agenten** ein. Synology, QNAP, TrueNAS, Ugreen & Co. laufen
mit Linux und liefern die Standard-MIBs.

```
Prometheus ──HTTP──► snmp-exporter (vmls4) ──SNMP UDP 161──► NAS
           ?target=<IP-NAS>&module=nas
```

Was gelesen wird (`snmp/snmp.yml`, Modul `nas`):

| OID | Name | Bedeutung |
|---|---|---|
| 1.3.6.1.2.1.25.3.3.1.2 | hrProcessorLoad | CPU-Last je Kern in % |
| 1.3.6.1.2.1.25.2.3.1.3 | hrStorageDescr | Name: „/volume1“, „Physical memory“ … |
| 1.3.6.1.2.1.25.2.3.1.4 | hrStorageAllocationUnits | Blockgrösse in Bytes |
| 1.3.6.1.2.1.25.2.3.1.5 / .6 | hrStorageSize / Used | Grösse / belegt in Blöcken |
| 1.3.6.1.4.1.2021.4.5 / .6 | memTotalReal / memAvailReal | RAM gesamt / frei (kB) |
| 1.3.6.1.2.1.31.1.1.1.6 / .10 | ifHCInOctets / OutOctets | Netzverkehr je Schnittstelle |

Disk belegt % = hrStorageUsed / hrStorageSize × 100. RAM- und Systembereiche
(`/dev`, `/proc` …) sind herausgefiltert (Regel `instanz:disk_belegt:prozent`).

## 1. Daten holen

Das Schul-NAS gehört der Schul-IT. Bei der Lehrperson erfragen:

- **IP-Adresse** des NAS
- **SNMP aktiv?** Read-Community (Standard `public`, v2c)
- Darf vmls4 das NAS auf **UDP 161** erreichen?

SNMP einschalten, falls erlaubt (nur lesen, keine Write-Community):

| NAS | Ort |
|---|---|
| Synology DSM | Systemsteuerung → Terminal & SNMP → SNMP → „SNMP-Dienst aktivieren“, v1/v2c, Community |
| QNAP QTS | Systemsteuerung → Netzwerk- & Dateidienste → SNMP |
| TrueNAS | System → Services → SNMP → Start automatically, Community |
| Ugreen UGOS | Systemsteuerung → Terminal/SNMP (je nach Version) |

## 2. Von vmls4 aus testen

```bash
sudo apt-get install -y snmp
snmpwalk -v2c -c public <IP-NAS> 1.3.6.1.2.1.25.2.3.1.3    # Volumes und Speicher
snmpwalk -v2c -c public <IP-NAS> 1.3.6.1.2.1.25.3.3.1.2    # CPU je Kern
```

Erwartet: Zeilen mit `STRING: "/volume1"` bzw. `INTEGER: 7`.

## 3. Eintragen

`prometheus/prometheus.yml`, Job `nas`: `"nas"` durch die IP ersetzen (ohne
Port). Andere Community: `snmp/snmp.yml` → `auths → schule → community`.

```bash
docker compose restart snmp-exporter prometheus
```

## 4. Prüfen

1. `curl -s "http://localhost:9116/snmp?target=<IP-NAS>&module=nas&auth=schule" | grep -E "hrProcessorLoad|hrStorageUsed"`
2. `http://<IP-vmls4>:9090` → Target health: **nas UP**
3. Grafana → Dashboard **NAS – Disk und CPU**

Abfragen von Hand:

```text
instanz:disk_belegt:prozent{job="nas"}
instanz:cpu_belegt:prozent{job="nas"}
```

## Schwellenwerte

Gleiche Regeln wie für die Server (`prometheus/regeln.yml`, Gruppe `server`):

| Alarm | Bedingung | Stufe |
|---|---|---|
| DiskWarning / DiskCritical | Volume > 80 % / > 90 % während 2 min | Warning / Critical |
| CPUWarning / CPUCritical | CPU > 80 % / > 90 % während 5 min | Warning / Critical |
| RAMWarning / RAMCritical | RAM > 80 % / > 90 % während 5 min | Warning / Critical |
| NichtErreichbar | NAS antwortet 1 min nicht auf SNMP | Critical |

## Gut zu wissen

- Taucht in „Belegung je Volume“ eine Zeile auf, die keine Disk ist, den
  Namen in `regeln.yml` beim Filter `hrStorageDescr!~"…"` ergänzen.
- Temperatur, RAID- und Disk-Zustand stehen nicht im Standard, sondern in der
  MIB des Herstellers (z. B. SYNOLOGY-DISK-MIB). Sie brauchen ein eigenes Modul,
  erzeugt mit dem
  [snmp generator](https://github.com/prometheus/snmp_exporter/tree/main/generator).
