#!/bin/sh
# Пересборка готового live-ISO ALT (remaster): замена squashfs, установка
# дополнительных пакетов в корень образа, пересборка гибридного ISO.
#
# Запускать в привилегированном контейнере с bind-монтированием каталога
# проекта, например:
#   podman run --rm -it --privileged \
#     -v "$PWD":/work:z -v /tmp/remaster:/remaster \
#     localhost/alt-handheld-base:latest \
#     sh /work/scripts/remaster-iso.sh BASE.iso OUT.iso "maliit-keyboard gptokeyb-handheld-control"
#
# Требует: xorriso, squashfs-tools, rpm/apt, grub2 (boot_hybrid.img берётся
# из самого ISO, если он там есть).
set -eu

BASE_ISO="${1:?укажите базовый ISO}"
OUT_ISO="${2:?укажите путь для результата}"
EXTRA_PKGS="${3:-}"
WORKDIR="${WORKDIR:-/remaster}"
REPO="${REPO:-https://mirror.yandex.ru/altlinux}"
BRANCH="${BRANCH:-Sisyphus}"
KERNEL_RPMS_DIR="${KERNEL_RPMS_DIR:-/work/kernel-pkg/decky-out}"

log() { echo "==> $*"; }

mkdir -p "$WORKDIR/apt-cache"
cp -n "$WORKDIR/root/var/cache/apt/archives/"*.rpm "$WORKDIR/apt-cache/" 2>/dev/null || true
chmod -R u+w "$WORKDIR/tree" "$WORKDIR/root" "$WORKDIR/live.new" 2>/dev/null || true
rm -rf "$WORKDIR/tree" "$WORKDIR/root" "$WORKDIR/live.new" "$WORKDIR/live.squashfs"
mkdir -p "$WORKDIR/tree"

log "1/7 распаковка дерева ISO"
xorriso -osirrox on -indev "$BASE_ISO" -extract / "$WORKDIR/tree"

log "1.5/7 язык и часовой пояс live по умолчанию"
for cfg in "$WORKDIR/tree/boot/grub/grub.cfg" "$WORKDIR/tree/EFI/BOOT/grub.cfg"; do
	[ -f "$cfg" ] || continue
	sed -i 's/lang=en_US/lang=ru_RU/g' "$cfg"
	sed -i 's/console=ttyS0,115200 //g; s/systemd.log_target=console //g' "$cfg"
	sed -i '/^[[:space:]]*linux /{/tz=/!s/$/ tz=Europe\/Moscow/}' "$cfg"
	sed -i '/^[[:space:]]*linux \/boot\/vmlinuz/{/amd_iommu=/!s/$/ amd_iommu=off/}' "$cfg"
done
ISOLINUX="$WORKDIR/tree/syslinux/isolinux.cfg"
if [ -f "$ISOLINUX" ]; then
	sed -i '/^[[:space:]]*append /{/lang=/!s/$/ lang=ru_RU/; /tz=/!s/$/ tz=Europe\/Moscow/; /amd_iommu=/!s/$/ amd_iommu=off/}' "$ISOLINUX"
fi

log "2/7 извлечение squashfs"
SQINSIDE=""
for cand in /live/filesystem.squashfs /LiveOS/squashfs.img; do
	if xorriso -indev "$BASE_ISO" -find "$(dirname "$cand")" -maxdepth 1 -name "$(basename "$cand")" 2>/dev/null | grep -q .; then
		SQINSIDE="$cand"
	fi
done
[ -n "$SQINSIDE" ] || SQINSIDE="/live"
xorriso -osirrox on -indev "$BASE_ISO" -extract "$SQINSIDE" "$WORKDIR/live.squashfs"
unsquashfs -d "$WORKDIR/root" "$WORKDIR/live.squashfs" >/dev/null 2>&1 || true

log "3/7 монтирование служебных ФС и настройка репозитория"
R="$WORKDIR/root"
mkdir -p "$R/var/cache/apt/archives"
cp -n "$WORKDIR/apt-cache/"*.rpm "$R/var/cache/apt/archives/" 2>/dev/null || true
mount -t proc proc "$R/proc" 2>/dev/null || true
mount --bind /dev "$R/dev" 2>/dev/null || true
mount --bind /sys "$R/sys" 2>/dev/null || true
cp /etc/resolv.conf "$R/etc/resolv.conf" 2>/dev/null || true
cat > "$R/etc/apt/sources.list" <<EOF
rpm [alt] $REPO $BRANCH/x86_64 classic
rpm [alt] $REPO $BRANCH/noarch classic
rpm [alt] $REPO $BRANCH/x86_64-i586 classic
EOF
rm -f "$R"/etc/apt/sources.list.d/*.list
if ! chroot "$R" /bin/sh -c "apt-get update -qq || (sleep 3 && apt-get update -qq)"; then
	log "переключаюсь на резервное зеркало ftp.altlinux.org"
	sed -i "s|$REPO|https://ftp.altlinux.org/pub/distributions/ALTLinux|g" "$R/etc/apt/sources.list"
	chroot "$R" /bin/sh -c "apt-get update -qq"
fi

apt_install() {
	chroot "$R" /bin/sh -c "apt-get -y install $*" && return 0
	log "повтор apt-get install после паузы"
	sleep 3
	chroot "$R" /bin/sh -c "apt-get update -qq && apt-get -y install $*" && return 0
	log "переключение apt на ftp.altlinux.org"
	sed -i "s|$REPO|https://ftp.altlinux.org/pub/distributions/ALTLinux|g" "$R/etc/apt/sources.list"
	chroot "$R" /bin/sh -c "apt-get update -qq && apt-get -y install $*"
}

log "4/7 обновление базовой системы и установка пакетов: ${EXTRA_PKGS:-нет}"
chroot "$R" /bin/sh -c "apt-get -y dist-upgrade" || {
	log "повтор dist-upgrade после паузы"
	sleep 3
	chroot "$R" /bin/sh -c "apt-get update -qq && apt-get -y dist-upgrade"
}
if [ -n "$EXTRA_PKGS" ]; then
	apt_install "$EXTRA_PKGS"
fi

log "4.4/7 установка пакетов из overlay/INSTALL-PACKAGES.txt"
if [ -f /work/overlay/INSTALL-PACKAGES.txt ]; then
	PKGS=$(grep -v '^#' /work/overlay/INSTALL-PACKAGES.txt | grep -v '^$' | tr '\n' ' ')
	if [ -n "$PKGS" ]; then
		apt_install "$PKGS"
	fi
fi
cp -n "$R/var/cache/apt/archives/"*.rpm "$WORKDIR/apt-cache/" 2>/dev/null || true
rm -f "$R/var/cache/apt/archives/"*.rpm 2>/dev/null || true
mkdir -p "$R/var/cache/apt/archives/partial" "$R/var/lib/apt/lists/partial"

log "4.45/7 установка собранного ядра (если есть в $KERNEL_RPMS_DIR)"
if [ -d "$KERNEL_RPMS_DIR" ] && ls "$KERNEL_RPMS_DIR"/kernel-image-decky-*.rpm >/dev/null 2>&1; then
	mkdir -p "$R/tmp/krpm"
	cp "$KERNEL_RPMS_DIR"/kernel-image-decky-*.rpm "$KERNEL_RPMS_DIR"/kernel-modules-drm-decky-*.rpm "$R/tmp/krpm/" 2>/dev/null || true
	chroot "$R" /bin/sh -c '
		rpm -qa "kernel-*cachyos-deckify*" "kernel-*deckyfy*" | xargs -r rpm -e --nodeps || true
		rm -rf /boot/*cachyos-deckify* /usr/lib/modules/*cachyos-deckify* /boot/*deckyfy* /usr/lib/modules/*deckyfy*
		rpm -ivh --noscripts --replacefiles /tmp/krpm/*.rpm
	'
	rm -rf "$R/tmp/krpm"
fi

log "4.5/7 копирование overlay (файлы поверх образа)"
if [ -d /work/overlay ]; then
	# cp -a копирует и симлинки, и пустые каталоги (нужно для runtime Steam)
	cp -a /work/overlay/. "$R/"
	# служебные списки — не часть образа
	rm -f "$R/INSTALL-PACKAGES.txt" "$R/REMOVE-PACKAGES.txt" "$R/REMOVE.txt"
fi
if [ -d /work/base/portprotonqt ]; then
	log "4.51/7 копирование предзагруженных префиксов и Proton (PortProtonQt)"
	mkdir -p "$R/etc/skel/PortProtonQt" "$R/home/deck/PortProtonQt"
	cp -a /work/base/portprotonqt/. "$R/etc/skel/PortProtonQt/"
	cp -a /work/base/portprotonqt/. "$R/home/deck/PortProtonQt/"
fi
if ls /work/out/rpms/alt-handheld-config-*.rpm >/dev/null 2>&1; then
	cp /work/out/rpms/alt-handheld-config-*.rpm "$R/tmp/"
	chroot "$R" /bin/sh -c 'rpm -Uvh --replacefiles --nodeps /tmp/alt-handheld-config-*.rpm && rm -f /tmp/alt-handheld-config-*.rpm'
fi

if ls /work/out/rpms/steamos-manager-*.rpm >/dev/null 2>&1; then
	cp /work/out/rpms/steamos-manager-*.rpm "$R/tmp/"
	chroot "$R" /bin/sh -c 'rpm -Uvh --replacefiles --nodeps /tmp/steamos-manager-*.rpm && rm -f /tmp/steamos-manager-*.rpm'
fi

if ls /work/out/rpms/deckybird-*.rpm >/dev/null 2>&1; then
	cp /work/out/rpms/deckybird-*.rpm "$R/tmp/"
	chroot "$R" /bin/sh -c 'rpm -Uvh --replacefiles --nodeps /tmp/deckybird-*.rpm && rm -f /tmp/deckybird-*.rpm'
fi

if ls /work/out/rpms/portprotonqt-git-*.rpm >/dev/null 2>&1; then
	log "4.52/7 установка portprotonqt-git (сборка из upstream git)"
	for pkg in portprotonqt portprotonqt-os; do
		chroot "$R" rpm -q "$pkg" >/dev/null 2>&1 && chroot "$R" rpm -e --nodeps "$pkg" || true
	done
	cp /work/out/rpms/portprotonqt-git-*.rpm "$R/tmp/"
	chroot "$R" /bin/sh -c 'apt-get -y install /tmp/portprotonqt-git-*.rpm && rm -f /tmp/portprotonqt-git-*.rpm'
fi

log "4.55/7 владелец домашнего каталога live-пользователя"
# overlay копируется с cp -a от root контейнера и меняет владельца /home/deck;
# без этого пользователь не может писать .cache — KDE остаётся без меню
if [ -d "$R/home/deck" ]; then
	chroot "$R" chown -R deck:deck /home/deck 2>/dev/null || true
fi
# Ярлык установщика должен быть доверенным launcher-ом KDE
for f in "$R/home/deck/Desktop/install.desktop" "$R/etc/skel/Desktop/install.desktop"; do
	[ -f "$f" ] && chmod 0755 "$f"
done

# chrony: демон работает от _chrony и должен писать drift в /var/lib/chrony
if [ -d "$R/var/lib/chrony" ] && chroot "$R" id _chrony >/dev/null 2>&1; then
	chroot "$R" chown -R _chrony:_chrony /var/lib/chrony 2>/dev/null || true
fi

log "4.6/7 правка gamescope-session-plus и ярлыка PortProtonQt"
GS="$R/usr/share/gamescope-session-plus/gamescope-session-plus"
if [ -f "$GS" ] && ! grep -q "alt-session-select desktop" "$GS"; then
	sed -i '/echo "gamescope failed" >>"$short_session_tracker_file"/a\tsudo -n /usr/local/bin/alt-session-select desktop || true' "$GS"
fi
PP_DESKTOP="$R/usr/share/applications/ru.linux_gaming.PortProtonQt.desktop"
[ -f "$PP_DESKTOP" ] && sed -i 's/^Categories=Game;Utility;/Categories=Game;/' "$PP_DESKTOP" || true

log "4.65/7 переключение дисплейного менеджера на SDDM"
chroot "$R" systemctl disable lightdm 2>/dev/null || true
chroot "$R" systemctl enable --force sddm 2>/dev/null || true

log "4.7/7 удаление файлов из overlay/REMOVE.txt"
if [ -f /work/overlay/REMOVE.txt ]; then
	grep -v '^#' /work/overlay/REMOVE.txt | grep -v '^$' | while read -r f; do
		rm -rf "$R/$f"
	done
fi

log "4.8/7 удаление пакетов из overlay/REMOVE-PACKAGES.txt"
if [ -f /work/overlay/REMOVE-PACKAGES.txt ]; then
	grep -v '^#' /work/overlay/REMOVE-PACKAGES.txt | grep -v '^$' | while read -r pkg; do
		chroot "$R" rpm -q "$pkg" >/dev/null 2>&1 && chroot "$R" rpm -e --nodeps "$pkg" || true
	done
fi

log "4.9/7 depmod и initrd для нового ядра"
if [ -d "$R/lib/modules" ]; then
	KREL=$(ls -1 "$R/lib/modules" | grep -E '^[0-9]' | head -n1)
	# overlay копируется с cp -a: модули должны принадлежать root
	chown -R 0:0 "$R/lib/modules/$KREL/updates" 2>/dev/null || true
	chroot "$R" depmod -a "$KREL" || log "depmod предупредил (не критично)"
	if [ -f "$R/boot/vmlinuz-$KREL" ] && [ ! -s "$R/boot/initrd-$KREL.img" ]; then
		chroot "$R" make-initrd -N -k "$KREL" || log "make-initrd в chroot завершился с кодом $?"
	fi
	if [ -f "$R/boot/vmlinuz-$KREL" ] && { ! cmp -s "$R/boot/vmlinuz-$KREL" "$WORKDIR/tree/boot/vmlinuz" || gzip -dc "$WORKDIR/tree/boot/initrd.img" 2>/dev/null | cpio -t 2>/dev/null | grep -qE "modules/$KREL/kernel/(sound|drivers/net/wireless|drivers/bluetooth)/"; }; then
		log "4.95/7 обновление /boot/vmlinuz и /boot/initrd.img на ISO под $KREL"
		cp "$R/boot/vmlinuz-$KREL" "$WORKDIR/tree/boot/vmlinuz"
		IRD="$WORKDIR/ird"
		rm -rf "$IRD" && mkdir -p "$IRD"
		(cd "$IRD" && gzip -dc "$WORKDIR/tree/boot/initrd.img" | cpio -id --quiet 2>/dev/null)
		rm -rf "$IRD"/usr/lib/modules/* "$IRD"/lib/modules/*
		mkdir -p "$IRD/usr/lib/modules/$KREL"
		cp -a "$R/usr/lib/modules/$KREL/kernel" "$R/usr/lib/modules/$KREL/modules.order" "$R/usr/lib/modules/$KREL/modules.builtin" "$R/usr/lib/modules/$KREL/modules.builtin.modinfo" "$IRD/usr/lib/modules/$KREL/" 2>/dev/null || true
		# Исключаем звук, Wi-Fi и Bluetooth из initrd: в initrd нет полных прошивок,
		# иначе probe падает с -2/-110 до switch_root в основной образ.
		rm -rf "$IRD/usr/lib/modules/$KREL/kernel/sound" \
		       "$IRD/usr/lib/modules/$KREL/kernel/drivers/net/wireless" \
		       "$IRD/usr/lib/modules/$KREL/kernel/net/wireless" \
		       "$IRD/usr/lib/modules/$KREL/kernel/drivers/bluetooth" \
		       "$IRD/usr/lib/modules/$KREL/kernel/net/bluetooth"
		mkdir -p "$R/tmp/ird_mod/usr/lib/modules"
		ln -sfn usr/lib "$R/tmp/ird_mod/lib"
		cp -a "$IRD/usr/lib/modules/$KREL" "$R/tmp/ird_mod/usr/lib/modules/"
		chroot "$R" depmod -b /tmp/ird_mod "$KREL"
		cp -a "$R/tmp/ird_mod/usr/lib/modules/$KREL/." "$IRD/usr/lib/modules/$KREL/"
		rm -rf "$R/tmp/ird_mod"
		(cd "$IRD" && find . | cpio -o -H newc --quiet | gzip -1 > "$WORKDIR/tree/boot/initrd.img")
		rm -rf "$IRD"
	fi
fi

log "5/7 отмонтирование служебных ФС"
umount "$R/dev" 2>/dev/null || true
umount "$R/sys" 2>/dev/null || true
umount "$R/proc" 2>/dev/null || true

log "6/7 упаковка squashfs"
mksquashfs "$R" "$WORKDIR/live.new" -comp zstd -Xcompression-level 15 -b 1048576 -noappend -processors "$(nproc)" > "$WORKDIR/mksquash.log" 2>&1

log "7/7 сборка гибридного ISO"
TREE="$WORKDIR/tree"
[ -f "$TREE/.exclude" ] || : > "$TREE/.exclude"
[ -f "$TREE/.mkisofsrc" ] || cp "$TREE/.disk/.mkisofsrc" "$TREE/.mkisofsrc" 2>/dev/null || true
rm -f "$TREE/live" "$TREE/live/filesystem.squashfs"
cp "$WORKDIR/live.new" "$TREE/live"

cd "$TREE"
xorriso -read_mkisofsrc -follow param -volume_date uuid "$(cat .disk/.uuid 2>/dev/null || date +%Y%m%d%H%M%S)00" -as mkisofs \
	-v -J -l -r -joliet-long -iso-level 3 -exclude-list .exclude \
	-eltorito-boot boot/grub/bios.img -no-emul-boot -boot-load-size 4 -boot-info-table \
	-partition_offset 16 --eltorito-catalog boot/grub/boot.cat --grub2-boot-info \
	--grub2-mbr boot/grub/i386-pc/boot_hybrid.img --mbr-force-bootable \
	-eltorito-alt-boot -e EFI/.efiboot.img -no-emul-boot \
	-append_partition 2 0xef EFI/.efiboot.img -appended_part_as_gpt \
	-o "$OUT_ISO" . > "$WORKDIR/mkisofs.log" 2>&1

log "готово: $OUT_ISO ($(stat -c %s "$OUT_ISO") байт)"
