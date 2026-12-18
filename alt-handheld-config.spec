Name: alt-handheld-config
Version: %{!?pkg_version:1.0.0}%{?pkg_version}
Release: %{!?pkg_release:alt4}%{?pkg_release}
Summary: System configs, scripts, sessions and agent skills for ALT Game Station
License: GPL-3.0-or-later
Group: System/Configuration/Other
BuildArch: noarch
AutoReqProv: no
Requires: deckybird

%description
System configuration, udev/sysctl tunings, SDDM/gamescope session scripts,
SteamOS compatibility helpers, and AI agent skills for ALT Game Station.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}
cp -a %{_sourcedir}/overlay/etc %{buildroot}/
cp -a %{_sourcedir}/overlay/usr %{buildroot}/
rm -rf \
  %{buildroot}/etc/calamares \
  %{buildroot}/etc/skel/.local/share/Steam \
  %{buildroot}/etc/skel/.steam

OVR="%{buildroot}/usr/share/alt-game-station/system-overrides"
mkdir -p "$OVR"
for rel in \
  etc/X11/sddm/Xsetup \
  etc/X11/sddm/sddm.conf \
  etc/skel/.bash_profile \
  etc/skel/.bashrc \
  etc/sysconfig/livecd-user.conf \
  etc/xdg/kdeglobals \
  etc/xdg/mimeapps.list \
  etc/hosts \
  etc/hostname \
  etc/locale.conf \
  etc/localtime \
  etc/timezone \
  etc/sddm.conf.d/autologin.conf \
  usr/lib/firmware/ath11k/QCA2066/hw2.1/amss.bin.xz \
  usr/lib/firmware/ath11k/QCA2066/hw2.1/board-2.bin.xz \
  usr/lib/firmware/ath11k/QCA2066/hw2.1/m3.bin.xz \
  usr/share/alsa/ucm2/conf.d/sof-nau8821-max/HiFi.conf \
  usr/bin/steamos-select-branch \
  usr/bin/steamos-session-select \
  usr/bin/steamos-update \
  usr/bin/jupiter-biosupdate
do
  if [ -e "%{buildroot}/$rel" ] || [ -L "%{buildroot}/$rel" ]; then
    mkdir -p "$OVR/$(dirname "$rel")"
    mv "%{buildroot}/$rel" "$OVR/$rel"
  fi
done

(
  cd %{buildroot}
  find . \( -type f -o -type l \) | sed 's|^\.||' | while IFS= read -r p; do
    case "$p" in
      /etc/sudoers.d/*) echo "%%attr(0440,root,root) \"$p\"" ;;
      /etc/skel/.config/PortProtonQt.conf) echo "%%config(noreplace) \"$p\"" ;;
      *) echo "\"$p\"" ;;
    esac
  done
) > %{_builddir}/files.list

%post
OVR="/usr/share/alt-game-station/system-overrides"
if [ -d "$OVR" ]; then
  (
    cd "$OVR"
    find . \( -type f -o -type l \) | sed 's|^\./||' | while IFS= read -r rel; do
      dst="/$rel"
      case "$rel" in
        etc/hosts|etc/hostname|etc/locale.conf|etc/localtime|etc/timezone|etc/sddm.conf.d/autologin.conf)
          [ -e "$dst" ] || [ -L "$dst" ] || { mkdir -p "$(dirname "$dst")"; cp -a "$OVR/$rel" "$dst"; }
          ;;
        *)
          mkdir -p "$(dirname "$dst")"
          cp -af "$OVR/$rel" "$dst"
          ;;
      esac
    done
  )
fi
rm -f /etc/sddm.conf.d/*.rpmnew /etc/sddm.conf.d/*.rpmsave >/dev/null 2>&1 || :
/sbin/udevadm control --reload-rules >/dev/null 2>&1 || :
/sbin/sysctl --system >/dev/null 2>&1 || :
/bin/systemctl daemon-reload >/dev/null 2>&1 || :

%triggerpostun -- alt-handheld-config
OVR="/usr/share/alt-game-station/system-overrides"
if [ -d "$OVR" ]; then
  (
    cd "$OVR"
    find . \( -type f -o -type l \) | sed 's|^\./||' | while IFS= read -r rel; do
      dst="/$rel"
      case "$rel" in
        etc/hosts|etc/hostname|etc/locale.conf|etc/localtime|etc/timezone|etc/sddm.conf.d/autologin.conf)
          [ -e "$dst" ] || [ -L "$dst" ] || { mkdir -p "$(dirname "$dst")"; cp -a "$OVR/$rel" "$dst"; }
          ;;
        *)
          mkdir -p "$(dirname "$dst")"
          cp -af "$OVR/$rel" "$dst"
          ;;
      esac
    done
  )
fi
/sbin/udevadm control --reload-rules >/dev/null 2>&1 || :

%files -f %{_builddir}/files.list
%defattr(-,root,root,-)
%dir /usr/share/alt-game-station
%dir /usr/share/alt-game-station/system-overrides
