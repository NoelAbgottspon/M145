# M145 – windows_exporter interaktiv installieren (vmwp1, vmwp2, weitere Windows-PCs)
#
# Installiert den Dienst windows_exporter (Port 9182), öffnet die Firewall
# für vmls4 und prüft, ob die Werte kommen.
#
# Aufruf (PowerShell, startet sich bei Bedarf selbst als Administrator):
#   powershell -ExecutionPolicy Bypass -File .\install-windows-exporter.ps1

$ErrorActionPreference = 'Stop'
$DienstName = 'windows_exporter'
$RegelName  = 'windows_exporter (M145)'

function Schritt($t) { Write-Host ""; Write-Host "== $t ==" -ForegroundColor Cyan }
function Gut($t)     { Write-Host $t -ForegroundColor Green }
function Warnung($t) { Write-Host $t -ForegroundColor Yellow }
function Fehler($t)  { Write-Host $t -ForegroundColor Red }

# Frage "Text" $true|$false -> $true bei Ja; Enter nimmt die Vorgabe
function Frage([string]$Text, [bool]$Vorgabe = $true) {
    $hinweis = if ($Vorgabe) { '[J/n]' } else { '[j/N]' }
    while ($true) {
        $a = (Read-Host "$Text $hinweis").Trim().ToLower()
        if ($a -eq '') { return $Vorgabe }
        if ($a -in 'j', 'ja', 'y', 'yes') { return $true }
        if ($a -in 'n', 'nein', 'no') { return $false }
        Write-Host 'Bitte j oder n eingeben.'
    }
}

function Ende([int]$Code = 0) {
    Write-Host ""
    Read-Host 'Enter zum Schliessen' | Out-Null
    exit $Code
}

# ------------------------------------------------------------ Administrator
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
         ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Write-Host 'Starte neu als Administrator ...'
    Start-Process powershell.exe -Verb RunAs -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    exit
}

Write-Host 'M145 – windows_exporter einrichten' -ForegroundColor Cyan
Write-Host "Computer: $env:COMPUTERNAME"

# ------------------------------------------------------------ Installation
$dienst = Get-Service $DienstName -ErrorAction SilentlyContinue
$installieren = $true
if ($dienst) {
    Warnung "windows_exporter ist schon installiert (Dienst: $($dienst.Status))."
    $installieren = Frage 'Neu installieren bzw. auf die neueste Version aktualisieren?' $false
} elseif (-not (Frage 'windows_exporter jetzt installieren?' $true)) {
    $installieren = $false
    Warnung 'Wird nicht installiert.'
}

$Port = 9182
if ($installieren) {
    $eingabe = Read-Host "Port (Enter = $Port)"
    if ($eingabe.Trim() -ne '') {
        if ($eingabe -match '^\d+$' -and [int]$eingabe -ge 1 -and [int]$eingabe -le 65535) {
            $Port = [int]$eingabe
            if ($Port -ne 9182) { Warnung "Port ${Port}: in prometheus/prometheus.yml auf vmls4 ebenfalls anpassen." }
        } else { Fehler 'Ungültiger Port, nehme 9182.' }
    }

    Schritt 'MSI holen'
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'amd64' }
    $msi = $null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $rel = Invoke-RestMethod 'https://api.github.com/repos/prometheus-community/windows_exporter/releases/latest' `
               -Headers @{ 'User-Agent' = 'M145-Installer' }
        $asset = $rel.assets | Where-Object { $_.name -like "*-$arch.msi" } | Select-Object -First 1
        if (-not $asset) { throw "Keine MSI für $arch in $($rel.tag_name)." }
        Write-Host "Neueste Version: $($rel.tag_name) ($($asset.name))"
        $msi = Join-Path $env:TEMP $asset.name
        $ProgressPreference = 'SilentlyContinue'   # sonst ist der Download in PS 5.1 sehr langsam
        Invoke-WebRequest $asset.browser_download_url -OutFile $msi -UseBasicParsing
        Gut "Heruntergeladen: $msi"
    } catch {
        Fehler "Download ging nicht: $($_.Exception.Message)"
        Write-Host 'MSI von Hand holen: https://github.com/prometheus-community/windows_exporter/releases'
        while (-not $msi) {
            $pfad = (Read-Host 'Pfad zur MSI (leer = abbrechen)').Trim('" ')
            if ($pfad -eq '') { Ende 1 }
            if (Test-Path $pfad -PathType Leaf) { $msi = (Resolve-Path $pfad).Path } else { Fehler 'Datei nicht gefunden.' }
        }
    }

    Schritt 'Installieren'
    $log = Join-Path $env:TEMP 'windows_exporter-install.log'
    $p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList @(
        '/i', "`"$msi`"", '/qn', '/norestart', "LISTEN_PORT=$Port", '/l*v', "`"$log`"")
    if ($p.ExitCode -notin 0, 3010) {
        Fehler "msiexec meldet Fehler $($p.ExitCode). Protokoll: $log"
        Ende 1
    }
    if ($p.ExitCode -eq 3010) { Warnung 'Installiert, Windows möchte einen Neustart.' }

    Set-Service $DienstName -StartupType Automatic
    Start-Service $DienstName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
    $dienst = Get-Service $DienstName
    if ($dienst.Status -ne 'Running') { Fehler "Dienst läuft nicht ($($dienst.Status)). Protokoll: $log"; Ende 1 }
    Gut 'Dienst windows_exporter läuft und startet mit Windows.'
} elseif ($dienst) {
    # Port des vorhandenen Dienstes aus seiner Befehlszeile lesen
    $pfad = (Get-CimInstance Win32_Service -Filter "Name='$DienstName'").PathName
    if ($pfad -match 'listen-address[= ]"?[^:" ]*:(\d+)') { $Port = [int]$Matches[1] }
    if ($dienst.Status -ne 'Running') {
        if (Frage "Dienst steht ($($dienst.Status)). Starten?" $true) { Start-Service $DienstName }
    }
} else {
    Ende 0
}

# ------------------------------------------------------------ Firewall
Schritt 'Firewall'
$vmls4 = ''
if (Frage "Eingehend TCP $Port in der Windows-Firewall freigeben?" $true) {
    while ($true) {
        $vmls4 = (Read-Host 'IP von vmls4 (nur sie darf zugreifen; Enter = alle)').Trim()
        if ($vmls4 -eq '') { break }
        $ip = $null
        if ([Net.IPAddress]::TryParse($vmls4, [ref]$ip)) { break }
        Fehler 'Keine gültige IP-Adresse, z. B. 192.168.10.10.'
    }
    Get-NetFirewallRule -DisplayName $RegelName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    $par = @{ DisplayName = $RegelName; Direction = 'Inbound'; Protocol = 'TCP'
              LocalPort = $Port; Action = 'Allow'; Profile = 'Any' }
    if ($vmls4) { $par.RemoteAddress = $vmls4 }
    New-NetFirewallRule @par | Out-Null
    if ($vmls4) { Gut "Regel '$RegelName': Port $Port nur von $vmls4." }
    else { Warnung "Regel '$RegelName': Port $Port von überall offen." }
} else {
    Warnung 'Firewall nicht geändert – Prometheus erreicht den PC dann evtl. nicht.'
}

# ------------------------------------------------------------ Prüfen
Schritt 'Prüfen'
try {
    $m = (Invoke-WebRequest "http://localhost:$Port/metrics" -UseBasicParsing -TimeoutSec 10).Content
    $n = ([regex]::Matches($m, '(?m)^windows_cpu_time_seconds_total')).Count
    if ($n -gt 0) { Gut "http://localhost:$Port/metrics liefert Werte ($n CPU-Zeilen)." }
    else { Warnung 'Metriken kommen, aber keine CPU-Werte – Collector cpu prüfen.' }
} catch {
    Fehler "http://localhost:$Port/metrics antwortet nicht: $($_.Exception.Message)"
}

if ($vmls4) {
    if (Test-Connection $vmls4 -Count 1 -Quiet) { Gut "vmls4 ($vmls4) antwortet auf Ping." }
    else { Warnung "vmls4 ($vmls4) antwortet nicht auf Ping (kann an deren Firewall liegen)." }
}

$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
       Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
       Select-Object -ExpandProperty IPAddress
$ip1 = if ($ips) { @($ips)[0] } else { '<IP>' }
$job = $env:COMPUTERNAME.ToLower()

Write-Host ""
Write-Host "IP dieses PCs: $($ips -join ', ')"
Write-Host ""
Write-Host 'Auf vmls4 prüfen:'
Write-Host "  curl -s http://${ip1}:$Port/metrics | grep windows_cpu_time_seconds_total | head -3"
Write-Host ""
Write-Host "In prometheus/prometheus.yml (Job $job), falls der Name nicht auflöst:"
Write-Host "  - targets: [`"${ip1}:$Port`"]"
Write-Host 'danach: docker compose restart prometheus'
Ende 0
