#!/usr/bin/env bash
# Annexe E : construit et lance rusternetes dans sa VM (lancé par Vagrant, en
# root). Idempotent : relancé, il reprend où il en était.
#
# - Docker : le kubelet de rusternetes crée les conteneurs des pods par
#   l'API Docker ;
# - Rust (rustup, canal stable) et protoc : le binaire tout-en-un ;
# - Node et npm : la console web (React, Vite) ;
# - un service systemd : rusternetes sur 0.0.0.0:6443, sans TLS ni
#   authentification (réglages par défaut du mode tout-en-un), joignable
#   seulement sur le réseau privé de VirtualBox.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
SRC=/opt/rusternetes
DATA=/var/lib/rusternetes

apt-get update -q
apt-get install -y -q docker.io git curl build-essential pkg-config libssl-dev \
	protobuf-compiler nodejs npm iptables >/dev/null
usermod -aG docker vagrant
systemctl enable --now docker

if [ ! -x /home/vagrant/.cargo/bin/cargo ]; then
	sudo -u vagrant sh -c 'curl -sSf https://sh.rustup.rs | sh -s -- -y -q --profile minimal'
fi

if [ ! -d "$SRC/.git" ]; then
	git clone -q "$RUSTERNETES_REPO" "$SRC"
fi
git -C "$SRC" fetch -q origin
git -C "$SRC" checkout -q "$RUSTERNETES_REF"
chown -R vagrant:vagrant "$SRC"

echo "compilation de rusternetes (release) : de longues minutes la première fois"
sudo -u vagrant sh -c "cd $SRC && ~/.cargo/bin/cargo build -q --release -p rusternetes"
echo "construction de la console"
sudo -u vagrant sh -c "cd $SRC/console && npm ci --no-audit --no-fund --loglevel=error && npm run -s build"

mkdir -p "$DATA"
# le réseau des pods : sans CNI, le kubelet met les pods sur ce réseau
# Docker, qu'il ne crée pas lui-même (constaté au commit figé)
docker network inspect rusternetes-network >/dev/null 2>&1 ||
	docker network create rusternetes-network >/dev/null
cat >/etc/systemd/system/rusternetes.service <<UNIT
[Unit]
Description=rusternetes, tout-en-un (annexe E)
After=docker.service network-online.target
Requires=docker.service

[Service]
WorkingDirectory=$DATA
ExecStart=$SRC/target/release/rusternetes --data-dir $DATA/cluster.db \\
  --volume-dir $DATA/volumes --console-dir $SRC/console/dist \\
  --container-runtime docker
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable rusternetes >/dev/null 2>&1
systemctl restart rusternetes
for _ in $(seq 60); do
	curl -sf http://127.0.0.1:6443/healthz >/dev/null && break
	sleep 2
done
curl -sf http://127.0.0.1:6443/healthz >/dev/null && echo "rusternetes répond sur le port 6443"
echo "rust : $(sudo -u vagrant sh -c "cd $SRC && ~/.cargo/bin/rustc --version")"
echo "commit : $(git -C "$SRC" rev-parse --short HEAD)"
