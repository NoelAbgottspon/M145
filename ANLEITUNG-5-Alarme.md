# Anleitung 5 – Schwellenwerte und Alarme (Live-Demo)

Ziel: Zeigen, wie Prometheus auf eine Überschreitung reagiert: Grafana färbt
orange/rot, der Alarm geht von Pending auf Firing, der Alertmanager meldet ihn.

## So funktioniert es

```
regeln.yml ──► Prometheus prüft alle 15 s ──► Alarm Pending ──(for abgelaufen)──► Firing
                                                                               │
                                                     Alertmanager :9093 ◄──────┘
                                                     (zusammenfassen, Mail)
```

| Zustand | Bedeutung |
|---|---|
| Inactive | Wert unter der Schwelle |
| Pending | Schwelle überschritten, die Wartezeit `for` läuft (kurze Spitzen lösen nichts aus) |
| Firing | Schwelle länger als `for` überschritten → geht an den Alertmanager |
| Resolved | Wert wieder unter der Schwelle, Alarm verschwindet von selbst |

Warning und Critical sind zwei Regeln auf denselben Wert. Feuern beide, zeigt
der Alertmanager nur Critical (`inhibit_rules` in `alertmanager.yml`).

## Schwellenwerte und Begründung

| Wert | Warning | Critical | for | Warum |
|---|---|---|---|---|
| CPU | > 80 % | > 90 % | 5 min | kurze Last ist normal (Updates, Start), Dauerlast nicht |
| RAM | > 80 % | > 90 % | 5 min | ab 90 % lagert das System aus, alles wird langsam |
| Disk | > 80 % | > 90 % | 2 min | bei 80 % bleibt Zeit zum Aufräumen, eine volle Disk stoppt Dienste |
| Toner | < 20 % | < 10 % | 5 min | 20 % = Ersatz bestellen, 10 % = wechseln |
| Papier | < 25 % | leer | 5 min | leeres Fach = Druckaufträge stehen |
| erreichbar | – | 1 min keine Antwort | 1 min | ein ausgefallenes Gerät ist immer kritisch |

## Wo man es sieht

| Wo | Was |
|---|---|
| Grafana, jedes Dashboard | Anzeigen und Graphen grün/orange/rot, gestrichelte Linien bei 80 und 90 % |
| Grafana → **Übersicht M145** | Tabelle „Aktive Alarme“ mit Stufe, Gerät, Zustand |
| `http://<IP-vmls4>:9090/alerts` | alle Regeln mit Zustand Inactive/Pending/Firing |
| `http://<IP-vmls4>:9093` | Alertmanager: was gemeldet wird, Stummschalten (Silence) |

## Demo 1: CPU auf vmls4 (der rote Faden)

Sensor: CPU-Auslastung von vmls4, Regel `instanz:cpu_belegt:prozent`.

```bash
nproc                                   # Anzahl Kerne
sudo apt-get install -y stress-ng
stress-ng --cpu 0 --timeout 8m          # alle Kerne voll, 8 Minuten
```

Ohne stress-ng: `for i in $(seq $(nproc)); do yes > /dev/null & done`, beenden
mit `killall yes`.

Ablauf (Grafana **vmls4 – Linux** daneben offen):

1. Nach ~30 s: CPU-Anzeige rot, Graph über beiden Linien
2. `:9090/alerts`: **CPUWarning** und **CPUCritical** auf **Pending**
3. Nach 5 min: beide **Firing**. Im Alertmanager steht nur **CPUCritical**
   (Warning unterdrückt), in Grafana → Übersicht erscheint er in der Tabelle.
4. stress-ng endet → Wert fällt, Alarme werden **Resolved**

Für eine kurze Präsentation `for: 5m` vorher auf `for: 30s` stellen
(`prometheus/regeln.yml`, `docker compose restart prometheus`) und danach
zurück.

## Demo 2: CPU auf vmwp1 (Windows)

PowerShell, je Kern ein Job, der rechnet:

```powershell
$jobs = 1..$env:NUMBER_OF_PROCESSORS | ForEach-Object { Start-Job { while ($true) {} } }
# … Demo …
$jobs | Stop-Job; $jobs | Remove-Job
```

Grafana: **Windows – $vm**, VM vmwp1.

## Demo 3: Disk voll

Linux (vmls4), Datei so gross wählen, dass `/` über 90 % kommt (`df -h /`):

```bash
fallocate -l 10G /tmp/demo-voll         # nach der Demo: rm /tmp/demo-voll
```

Windows (vmwp1), Grösse in Bytes (hier 10 GB):

```powershell
fsutil file createnew C:\demo-voll.bin 10737418240    # danach: del C:\demo-voll.bin
```

Nach 2 min **DiskCritical** Firing.

## Demo 4: Gerät fällt aus

Auf vmwp2 den Dienst stoppen: `Stop-Service windows_exporter` (oder die VM
herunterfahren). Target health: vmwp2 **DOWN**, nach 1 min **NichtErreichbar**
Firing. `Start-Service windows_exporter` → Resolved.

## Mail statt nur Anzeige (optional)

In `alertmanager/alertmanager.yml` den Block `mail` einkommentieren, SMTP-Daten
eintragen, oben `receiver: mail` setzen, `docker compose restart alertmanager`.
Prüfen: `docker compose exec alertmanager amtool check-config /etc/alertmanager/alertmanager.yml`.

## Regeln ändern

```bash
nano prometheus/regeln.yml
docker compose exec prometheus promtool check rules /etc/prometheus/regeln.yml   # SUCCESS
docker compose restart prometheus
git add -A && git commit -m "M145: Schwellenwerte …" && git push                   # sichern
```
