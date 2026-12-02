# Anleitung 3 – Schuldrucker: Toner und Papier über SNMP

Ziel: Tonerstand und Papier je Fach des Schuldruckers in Grafana, mit Alarm
bei wenig Toner oder leerem Fach.

## So funktioniert es

Auf einem Drucker lässt sich kein Exporter installieren. Fast jeder
Netzwerkdrucker hat aber einen **SNMP-Agenten** eingebaut, der die Werte nach
einem Standard (Printer-MIB, RFC 3805) meldet, unabhängig vom Hersteller.

```
Prometheus ──HTTP──► snmp-exporter (vmls4) ──SNMP UDP 161──► Drucker
           ?target=<IP-Drucker>&module=drucker
```

Was gelesen wird (`snmp/snmp.yml`, Modul `drucker`):

| OID | Name | Bedeutung |
|---|---|---|
| 1.3.6.1.2.1.43.11.1.1.6 | prtMarkerSuppliesDescription | Name: „Black Toner“, „Drum“ … |
| 1.3.6.1.2.1.43.11.1.1.8 | prtMarkerSuppliesMaxCapacity | volle Menge |
| 1.3.6.1.2.1.43.11.1.1.9 | prtMarkerSuppliesLevel | aktueller Stand |
| 1.3.6.1.2.1.43.8.2.1.13 | prtInputName | Name des Fachs |
| 1.3.6.1.2.1.43.8.2.1.9 | prtInputMaxCapacity | Blätter, wenn voll |
| 1.3.6.1.2.1.43.8.2.1.10 | prtInputCurrentLevel | Blätter jetzt |
| 1.3.6.1.2.1.25.3.5.1.1 | hrPrinterStatus | 3 bereit, 4 druckt, 5 wärmt auf |

Prozent = Stand / volle Menge × 100 (Regel `drucker:toner:prozent` in
`prometheus/regeln.yml`). Sonderwerte: **-3** = „noch etwas vorhanden“ (ohne
Zahl), **-2** = unbekannt. Solche Einträge fallen aus der Prozentrechnung und
lösen keinen Alarm aus.

## 1. Daten holen

Der Schuldrucker gehört der Schul-IT. Bei der Lehrperson erfragen:

- **IP-Adresse** des Druckers (oder am Drucker: Menü → Netzwerk / Konfigurationsseite drucken)
- **SNMP aktiv?** und die **Read-Community** (Standard `public`, SNMP v1/v2c)
- Darf vmls4 den Drucker auf **UDP 161** erreichen?

Ist SNMP aus und du darfst es einschalten: Weboberfläche des Druckers
(`http://<IP-Drucker>`) → Netzwerk/Sicherheit → SNMP → v1/v2c aktivieren,
Read-Community setzen, **keine** Write-Community.

## 2. Von vmls4 aus testen

```bash
sudo apt-get install -y snmp
snmpwalk -v2c -c public <IP-Drucker> 1.3.6.1.2.1.43.11.1.1.6    # Namen der Toner
snmpwalk -v2c -c public <IP-Drucker> 1.3.6.1.2.1.43.11.1.1.9    # Stand
```

Erwartet: Zeilen wie `… = STRING: "Black Cartridge HP 26A"` und `… = INTEGER: 45`.
`Timeout: No Response` = falsche IP, SNMP aus, falsche Community oder Firewall.

## 3. Eintragen

`prometheus/prometheus.yml`, Job `drucker`: `"drucker"` durch die IP ersetzen
(ohne Port):

```yaml
    static_configs:
      - targets: ["192.168.10.50"]
```

Ist die Community nicht `public`: in `snmp/snmp.yml` unter `auths → schule →
community` ändern.

```bash
docker compose restart snmp-exporter prometheus
```

## 4. Prüfen

1. Direkt den snmp-exporter fragen:
   `curl -s "http://localhost:9116/snmp?target=<IP-Drucker>&module=drucker&auth=schule" | grep prtMarker`
2. `http://<IP-vmls4>:9090` → Target health: **drucker UP**
   (der Drucker wird nur jede Minute abgefragt)
3. Grafana → Dashboard **Drucker – Toner und Papier**

Abfrage von Hand:

```text
drucker:toner:prozent
```

## Schwellenwerte

| Alarm | Bedingung | Stufe |
|---|---|---|
| TonerWarning | Toner/Trommel < 20 % während 5 min | Warning |
| TonerCritical | < 10 % | Critical |
| PapierWarning | Fach < 25 % | Warning |
| PapierLeer | Fach leer (0 Blätter) | Critical |

Bypass/Mehrzweckfach ist ausgenommen, das ist fast immer leer.

**Demo:** Ein Papierfach herausziehen oder leeren. Nach dem nächsten Abruf
steht es auf 0 %, nach 5 min feuert **PapierLeer**. Das klappt nur, wenn der
Drucker den Papierstand als Zahl meldet und nicht nur als -3.

## Gut zu wissen

- Viele Drucker melden Papier nur als „vorhanden/leer“ (-3 bzw. 0). Dann zeigt
  das Dashboard bei Papier nichts in %, der Alarm **PapierLeer** funktioniert
  trotzdem.
- Werte, die nicht im Standard stehen (Seitenzähler je Farbe, Fehlermeldungen
  des Herstellers), brauchen die MIB des Herstellers und den
  [snmp generator](https://github.com/prometheus/snmp_exporter/tree/main/generator).
