#!/bin/sh
# Auf vmls4 (Linux-Server) ausführen:  sudo sh vmls4-node-exporter.sh
# Installiert den node_exporter als Dienst (Port 9100).
set -e

if command -v apt-get >/dev/null; then
  # Debian/Ubuntu: Paket aus den Distributions-Quellen
  apt-get update
  apt-get install -y prometheus-node-exporter
  systemctl enable --now prometheus-node-exporter
elif command -v docker >/dev/null; then
  # sonst als Container
  docker run -d --name node-exporter --restart unless-stopped \
    --net host --pid host -v /:/host:ro,rslave \
    prom/node-exporter:v1.13.1 --path.rootfs=/host
else
  echo "Weder apt noch docker gefunden – Binärdatei von https://prometheus.io/download/#node_exporter holen."
  exit 1
fi

# Firewall (falls ufw aktiv): nur die Monitor-VM darf auf 9100
if command -v ufw >/dev/null && ufw status | grep -q active; then
  echo "ufw aktiv: ufw allow from <IP-Monitor-VM> to any port 9100 proto tcp"
fi

echo "Test: curl -s http://localhost:9100/metrics | head"
