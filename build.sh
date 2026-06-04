#!/bin/sh

mkdir iso initrd
echo Downloading iso
wget -q https://ftp.debian.org/debian/dists/stable/main/installer-amd64/current/images/netboot/mini.iso
echo Unpacking iso
xorriso -osirrox on -indev mini.iso -extract / iso
echo Unpacking initrd
cd initrd && gzip -dc ../iso/initrd.gz | cpio -idm
rm -rf ../iso/initrd.gz && rm ../mini.iso

echo Configuring
mkdir -p ./etc/dpkg/dpkg.cfg.d/
tee ./etc/dpkg/dpkg.cfg.d/01_nodoc > /dev/null <<'EOF'
path-exclude=/usr/share/doc/*
path-include=/usr/share/doc/*/copyright
path-exclude=/usr/share/man/*
path-exclude=/usr/share/info/*
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/en*
EOF

sudo tee ../iso/boot/grub/grub.cfg > /dev/null <<'EOF'
set timeout=0
set default=0

if [ x$feature_default_font_path = xy ] ; then
   font=unicode
else
   font=$prefix/font.pf2
fi

if loadfont $font ; then
  set gfxmode=1024x768
  set gfxpayload=keep
  insmod efi_gop
  insmod efi_uga
  insmod video_bochs
  insmod video_cirrus
  insmod gfxterm
  insmod png
  echo "Loading bootloader..."
  terminal_output gfxterm
fi

set menu_color_normal=cyan/blue
set menu_color_highlight=white/blue

insmod play
play 960 440 1 0 4 440 1

menuentry 'Install' {
    set background_color=black
    linux    /linux vga=788 --- auto=true priority=high preseed/file=/etc/preseed.cfg
    initrd   /initrd.gz
}
EOF

tee ./etc/preseed.cfg > /dev/null <<'EOF'
### Locale / keyboard
d-i debian-installer/locale string en_US.UTF-8
d-i keyboard-configuration/xkb-keymap select us

### Network
d-i netcfg/get_hostname string dodeb
d-i netcfg/get_domain string local

### Mirrors
d-i apt-setup/use_mirror boolean true
d-i mirror/country string manual
d-i mirror/http/hostname string deb.debian.org
d-i mirror/http/directory string /debian
d-i mirror/http/proxy seen false

### APT / packages
d-i base-installer/install-recommends boolean false
d-i pkgsel/install-language-support boolean false
popularity-contest popularity-contest/participate boolean false

### NO TASKSEL
tasksel tasksel/first multiselect

### Minimal packages only
d-i pkgsel/include string \
openssh-server nano mc curl wget busybox-static zstd ca-certificates

### Bootloader
d-i grub-installer/only_debian boolean true
d-i grub-installer/with_other_os boolean false

### Time
d-i clock-setup/utc boolean true
d-i time/zone string UTC

### Late command
d-i preseed/late_command string \
cp /etc/post.sh /target/tmp/post.sh; \
chmod +x /target/tmp/post.sh; \
in-target /tmp/post.sh
EOF

cp ../post.sh ./etc/post.sh

echo Packing initrd
find . | cpio -H newc -o | gzip -9 > ../iso/initrd.gz

echo Packing iso
cd .. && xorriso -as mkisofs \
  -r -V "dodeb" \
  -o dodeb.iso \
  -J -joliet-long \
  -cache-inodes \
  -isohybrid-mbr /usr/lib/ISOLINUX/isohdpfx.bin \
  -partition_offset 16 \
  -A "dodeb" \
  -b /isolinux.bin \
  -c /boot.cat \
  -no-emul-boot \
  -boot-load-size 4 \
  -boot-info-table \
  -eltorito-alt-boot \
  -e boot/grub/efi.img \
  -no-emul-boot \
  iso

echo Done