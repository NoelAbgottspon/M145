# Anleitung 2 – vmwp1 und vmwp2: windows_exporter

Ziel: Die Werte beider Windows-PCs (CPU, RAM, Disk, Netz, Dienste) kommen in
Prometheus auf vmls4 an. Die Schritte sind auf beiden VMs gleich.

## Voraussetzungen

- Stack auf vmls4 läuft (Anleitung 1)
- Admin-Zugang auf vmwp1 und vmwp2
- IP-Adressen von vmls4, vmwp1, vmwp2; `ping <IP-vmwp1>` von vmls4 aus geht

## 1. windows_exporter installieren (auf jeder Windows-VM)

1. Neueste MSI `windows_exporter-<version>-amd64.msi` von
   https://github.com/prometheus-community/windows_exporter/releases herunterladen
2. PowerShell **als Administrator**:

```powershell
cd $env:USERPROFILE\Downloads
msiexec /i windows_exporter-<version>-amd64.msi
Get-Service windows_exporter
```

Erwartet: **Running**. Der Dienst startet ab jetzt mit Windows.

3. Im Browser auf der VM `http://localhost:9182/metrics`: lange Liste mit
   `windows_…`-Zeilen.

## 2. Firewall öffnen

Nur vmls4 darf den Port erreichen:

```powershell
New-NetFirewallRule -DisplayName "windows_exporter" -Direction Inbound `
  -Protocol TCP -LocalPort 9182 -RemoteAddress <IP-vmls4> -Action Allow
```

## 3. Von vmls4 aus prüfen

```bash
curl -s http://<IP-vmwp1>:9182/metrics | grep windows_cpu_time_seconds_total | head -3
curl -s http://<IP-vmwp2>:9182/metrics | grep windows_cpu_time_seconds_total | head -3
```

Kommt nichts: Firewall oder Netz, nicht Prometheus.

## 4. In Prometheus eintragen

Beide Jobs stehen schon in `prometheus/prometheus.yml` (`vmwp1:9182`,
`vmwp2:9182`). Lösen die Namen auf vmls4 nicht auf (`ping vmwp1`), die IP
eintragen:

```bash
cd M145
nano prometheus/prometheus.yml      # z. B. targets: ["192.168.10.21:9182"]
docker compose restart prometheus
```

`http://<IP-vmls4>:9090` → **Status → Target health**: vmwp1 und vmwp2 **UP**.

| DOWN mit | Lösung |
|---|---|
| `no such host` | Name löst nicht auf → IP eintragen |
| `context deadline exceeded` | Firewall (Schritt 2) oder falsche IP |
| `connection refused` | Dienst läuft nicht: `Start-Service windows_exporter` |

## 5. In Grafana

Dashboard **Windows – $vm** (Ordner M145). Oben links bei **VM** zwischen
vmwp1 und vmwp2 wechseln. Das ist die Vorlage (Template): ein Dashboard für
alle Windows-PCs, ein weiterer PC erscheint von selbst in der Auswahl, sobald
er in `prometheus.yml` steht.

Abfrage von Hand (Explore → Code):

```text
100 - avg(rate(windows_cpu_time_seconds_total{job="vmwp1", mode="idle"}[2m])) * 100
```

## Weiterer Windows-PC

Schritte 1–3 auf dem PC, in `prometheus.yml` einen Job wie `vmwp2` mit neuem
Namen kopieren, `docker compose restart prometheus`.

## Gut zu wissen

- Prometheus fragt den PC (Pull). Ist der PC aus, wird das Target DOWN und
  nach 1 min feuert der Alarm **NichtErreichbar**.
- Nur Metriken der Standard-Collectors (cpu, memory, logical_disk, net, os,
  service, system …). Weitere schaltet man bei der Installation zu:
  `msiexec /i … ENABLED_COLLECTORS="[defaults],process"`.
