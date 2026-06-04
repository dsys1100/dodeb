#!/bin/sh
set -e
export DEBIAN_FRONTEND=noninteractive

echo ""
echo ""
echo "Postinstall script started"
echo ""
echo ""

echo "[1/9] Modify Debian repos"
rm -f /etc/apt/sources.list && rm -f /etc/apt/sources.list.d/*
cat > /etc/apt/sources.list.d/debian.sources << 'EOF'
Types: deb
URIs: http://deb.debian.org/debian
Suites: stable stable-updates
Components: main
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: http://security.debian.org/debian-security
Suites: stable-security
Components: main
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

echo "[2/9] Disable documentation"
mkdir -p /etc/dpkg/dpkg.cfg.d
cat > /etc/dpkg/dpkg.cfg.d/01_nodoc << 'EOF'
path-exclude=/usr/share/doc/*
path-include=/usr/share/doc/*/copyright
path-exclude=/usr/share/man/*
path-exclude=/usr/share/info/*
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/en*
EOF

echo "[3/9] Configure journal"
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/volatile.conf << 'EOF'
[Journal]
Storage=volatile
RuntimeMaxUse=64M
EOF

echo "[4/9] Install Docker"
apt-get update
apt-get install -y --no-install-recommends docker.io docker-cli docker-compose
systemctl enable docker && systemctl enable ssh

echo "[5/9] Remove bloat apps"
apt-get -y purge tasksel tasksel-data installation-report os-prober man-db info apt-listchanges eject

echo "[6/9] Configure initramfs"
mkdir -p /etc/initramfs-tools/conf.d
cat > /etc/initramfs-tools/conf.d/minimal << 'EOF'
MODULES=dep
COMPRESS=zstd
EOF
update-initramfs -u || true

echo "[7/9] Configure GRUB"
rm -f /etc/default/grub
cat > /etc/default/grub << 'EOF'
GRUB_DEFAULT=0
GRUB_TIMEOUT=1
GRUB_DISTRIBUTOR=`( . /etc/os-release && echo ${NAME} )`
GRUB_CMDLINE_LINUX_DEFAULT=""
GRUB_DISABLE_OS_PROBER=true
GRUB_DISABLE_RECOVERY=true
EOF
update-grub || true

echo "[8/9] Remove bloat files"
rm -rf /usr/share/man/* && rm -rf /usr/share/info/*
find /usr/share/doc -type f ! -name copyright -delete
find /usr/share/doc -type d -empty -delete

echo "[9/9] Finalizing"
apt-get clean
passwd -l root
rm -f /tmp/post.sh