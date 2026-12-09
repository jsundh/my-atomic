#!/usr/bin/bash
# Turns a built image into a titanoboa-compatible live root, adapted from
# ublue-os/bazzite installer/build.sh. It keeps the image's own kernel so the
# NVIDIA kmods still load, which means Secure Boot must be off to boot it.
set -exo pipefail

mkdir -p "$(realpath /root)"

dnf install -y dracut-live livesys-scripts grub2-efi-x64-cdboot

kernel=$(kernel-install list --json pretty | jq -r '.[] | select(.has_kernel == true) | .version')
DRACUT_NO_XATTR=1 dracut -v --force --reproducible --no-hostonly \
    --add "dmsquash-live dmsquash-live-autooverlay" \
    "/usr/lib/modules/${kernel}/initramfs.img" "${kernel}"

if [[ -d /usr/share/wayland-sessions ]] && ls /usr/share/wayland-sessions/plasma*.desktop >/dev/null 2>&1; then
    session=kde
    install -Dm644 /dev/stdin /etc/skel/.config/kwalletrc <<'EOF'
[Wallet]
Enabled=false
EOF
else
    session=gnome
fi
sed -i "s/^livesys_session=.*/livesys_session=${session}/" /etc/sysconfig/livesys
systemctl enable livesys.service livesys-late.service

# Updaters and first-boot setup have nothing to do in a throwaway session.
for s in \
    rpm-ostreed-automatic.timer uupd.timer bootloader-update.service \
    brew-setup.service brew-update.timer brew-upgrade.timer \
    flatpak-preinstall.service \
    ublue-system-setup.service bazzite-hardware-setup.service ublue-hardware-setup.service \
    greenboot-healthcheck.service greenboot-set-rollback-trigger.service; do
    systemctl disable "$s" 2>/dev/null || :
done

# The live root is an overlay on a small /run tmpfs; ostree and podman need more.
rm -rf /var/tmp
mkdir /var/tmp
cat >/etc/systemd/system/var-tmp.mount <<'EOF'
[Unit]
Description=Larger tmpfs for /var/tmp on live system

[Mount]
What=tmpfs
Where=/var/tmp
Type=tmpfs
Options=size=50%%,nr_inodes=1m

[Install]
WantedBy=local-fs.target
EOF
systemctl enable var-tmp.mount

# systemd-tmpfiles fails to label targets when /mnt is a symlink.
rm /mnt
mkdir /mnt

mkdir -p /boot/efi
cp -av /usr/lib/efi/*/*/EFI /boot/efi/

mkdir -p /usr/lib/bootc-image-builder
cp /src/iso.yaml /usr/lib/bootc-image-builder/iso.yaml

dnf clean all
