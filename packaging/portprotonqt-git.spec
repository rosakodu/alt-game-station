%define xdg_name ru.linux_gaming.PortProtonQt
%define _unpackaged_files_terminate_build 1

Name: portprotonqt-git
Version: %{!?pkg_version:2560.fd82706326}%{?pkg_version}
Release: %{!?pkg_release:alt1}%{?pkg_release}
Summary: Modern GUI for managing and launching games from PortProton and Steam (Git build)
License: GPL-3.0
Group: Games/Other
Url: https://git.linux-gaming.ru/Linux-Gaming/PortProtonQt
Source: %name-%version.tar.gz
ExclusiveArch: x86_64

BuildRequires(pre): meson rpm-build-python3
BuildRequires: gcc gettext git-core pkg-config
BuildRequires: libvulkan-devel libSDL3-devel
BuildRequires: libavformat-devel libavcodec-devel libavutil-devel
BuildRequires: libswscale-devel libswresample-devel
BuildRequires: libwebp-devel libjxl-devel
BuildRequires: libwayland-client-devel libX11-devel

Requires: qt6-svg udev pciutils mesa-info qt6-imageformats libqt6-multimedia
Requires: python3-module-babel python3-module-dbus-fast python3-module-evdev
Requires: python3-module-libarchive-c python3-module-orjson python3-module-pefile
Requires: python3-module-pillow python3-module-psutil python3-module-pyside6
Requires: python3-module-rapidfuzz python3-module-requests python3-module-tqdm
Requires: python3-module-vdf python3-module-websocket-client
Requires: python3-module-qrcode
Provides: portprotonqt = %EVR
Conflicts: portprotonqt

# False positive from scripts
%filter_from_requires /gamemode-daemon/d
%filter_from_requires /plasma-workspace/d
%filter_from_requires /setxkbmap/d
%filter_from_requires /xfconf-utils/d
%filter_from_requires /qdbus/d
%filter_from_requires /xrandr/d
%filter_from_requires /xkbcomp/d

%description
Modern GUI for managing and launching games from PortProton, Steam, Epic Games
Store and GOG. Built from the upstream PortProtonQt Git repository.

%prep
%setup -q

%build
%meson -Dnightly=true -Dpython_purelibdir=%python3_sitelibdir -Dudev_rulesdir=%_udevrulesdir
%meson_build

%install
%meson_install
%find_lang portprotonqt

bash ./dev-scripts/generate-completions.sh
install -Dm 0644 completions/portprotonqt %buildroot%_datadir/bash-completion/completions/portprotonqt
install -Dm 0644 completions/portprotonqt.fish %buildroot%_datadir/fish/vendor_completions.d/portprotonqt.fish
install -Dm 0644 completions/_portprotonqt %buildroot%_datadir/zsh/site-functions/_portprotonqt

%files -f portprotonqt.lang
%doc LICENSE
%_bindir/portprotonqt
%_bindir/vk_gpu_info
%_desktopdir/%xdg_name.desktop
%_desktopdir/%xdg_name.log.desktop
%_desktopdir/%xdg_name.silent.desktop
%_datadir/mime/packages/%xdg_name.xml
%_datadir/metainfo/%xdg_name.metainfo.xml
%_datadir/portproton/
%_datadir/bash-completion/completions/portprotonqt
%_datadir/fish/vendor_completions.d/portprotonqt.fish
%_datadir/zsh/site-functions/_portprotonqt
%_iconsdir/hicolor/scalable/apps/%xdg_name.svg
%_udevrulesdir/60-portprotonqt.rules
%_datadir/polkit-1/rules.d/%xdg_name.rules
%_sysusersdir/portprotonqt.conf
%python3_sitelibdir/portprotonqt/

%changelog
* Fri Dec 18 2026 ALT Game Station <noreply@altlinux.org> 2560.fd82706326-alt1
- build from upstream PortProtonQt Git
