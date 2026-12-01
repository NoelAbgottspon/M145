Am Ende läuft Docker mit dem Compose-Plugin auf der Monitor-VM, und du kannst `docker compose` ohne `sudo` verwenden. Das ist die Voraussetzung für das vorbereitete Setup .

## Voraussetzungen

- Monitor-VM mit Ubuntu (22.04 / 24.04) oder Debian (12 / 13), 64 Bit
- Benutzer mit `sudo`-Rechten, Zugang per SSH oder Konsole
- Internetzugang (Paketquellen von Docker und Docker Hub für die Images)

## Schritte

1. Alte oder inoffizielle Pakete entfernen (falls vorhanden, Fehlermeldungen sind ok):

   ```bash
   for p in docker.io docker-doc docker-compose podman-docker containerd runc; do sudo apt-get remove -y $p; done
   ```

2. Schlüssel der Docker-Paketquelle einrichten:

   ```bash
   sudo apt-get update
   sudo apt-get install -y ca-certificates curl
   sudo install -m 0755 -d /etc/apt/keyrings
   . /etc/os-release
   sudo curl -fsSL https://download.docker.com/linux/$ID/gpg -o /etc/apt/keyrings/docker.asc
   sudo chmod a+r /etc/apt/keyrings/docker.asc
   ```

3. Paketquelle eintragen (funktioniert für Ubuntu und Debian):

   ```bash
   . /etc/os-release
   sudo tee /etc/apt/sources.list.d/docker.sources > /dev/null <<EOF
   Types: deb
   URIs: https://download.docker.com/linux/$ID
   Suites: ${UBUNTU_CODENAME:-$VERSION_CODENAME}
   Components: stable
   Signed-By: /etc/apt/keyrings/docker.asc
   EOF
   sudo apt-get update
   ```

4. Docker Engine und Compose-Plugin installieren:

   ```bash
   sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
   ```

5. Testen:

   ```bash
   sudo docker run --rm hello-world
   docker compose version
   ```

   Erwartet: „Hello from Docker!“ und eine Versionsnummer von Docker Compose.

6. Docker ohne `sudo` erlauben:

   ```bash
   sudo usermod -aG docker $USER
   ```

   Danach **ab- und wieder anmelden** (oder `newgrp docker`), dann prüfen: `docker ps` ohne Fehler.

7. Docker beim Start der VM automatisch starten (meist schon aktiv):

   ```bash
   sudo systemctl enable --now docker containerd
   ```

Danach weiter mit der Anleitung „Basisinstallation Prometheus & Grafana und erster Sensor“.

## Probleme

| Meldung | Ursache / Lösung |
|---|---|
| `permission denied ... docker.sock` | Schritt 6 nicht gemacht oder nicht neu angemeldet |
| `docker: 'compose' is not a docker command` | `docker-compose-plugin` fehlt (Schritt 4) |
| `pull access denied` / Timeout beim Download | kein Internet oder Schul-Proxy: Lehrperson fragen; sonst Images zu Hause mit `docker save` in eine Datei packen und auf der VM mit `docker load` laden |
| `port is already allocated` | Port 3000/9090 belegt: `sudo ss -tlnp` zeigt, wer ihn nutzt |
| Firewall blockiert den Browser | `sudo ufw allow 3000,9090/tcp` (nur falls ufw aktiv) |

## Images offline mitbringen (falls die VM kein Internet hat)

Zu Hause (Rechner mit Docker, amd64):

```bash
cd M145-prometheus-grafana   # aus dem ZIP
docker compose pull
docker save $(docker compose config --images) -o m145-images.tar
```

Auf der VM: `docker load -i m145-images.tar`, dann `docker compose up -d`.

## Quelle

- https://docs.docker.com/engine/install/ubuntu/
- https://docs.docker.com/engine/install/debian/
- https://docs.docker.com/engine/install/linux-postinstall/
