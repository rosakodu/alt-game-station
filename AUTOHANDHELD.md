# ALT Handheld — регламент и архитектура проекта

Документ задает требования, архитектуру и правила сборки дистрибутива **ALT Handheld** на базе ALT Linux Sisyphus.

Дополнительно изучите [AGENTS.md](AGENTS.md) и [CONTRIBUTING.md](CONTRIBUTING.md).

Доступный обзор проекта находится в [README.md](README.md).

---

## 1. Цель и целевые устройства

Проект создает live/устанавливаемый ISO-образ для портативных консолей и игровых ПК:

- Steam Deck (LCD `Jupiter` / OLED `Galileo`);
- ASUS ROG Ally / Ally X;
- Lenovo Legion Go;
- MSI Claw, GPD Win, OneXPlayer;
- ПК с GPU AMD и Intel.

Система предоставляет два режима: **Игровой режим** (`gamescope-session-steam`) и **Рабочий стол** (KDE Plasma Wayland). Переключение выполняет `alt-session-select`.

---

## 2. Жесткие правила разработки

1. **База:** используйте только ALT Linux Sisyphus (`rpm`, `apt-get`). Не смешивайте сторонние пакетные репозитории.
2. **Именование ядра:** строка релиза (`uname -r`) всегда оканчивается на `-decky-alt` (пример: `7.3.8-decky-alt`).
3. **Кодировка спеков:** файлы `.spec` содержат только ASCII-символы. ALT `rpmbuild` отклоняет кириллицу в спеках.
4. **Проверка ядра:** проверяйте `uname -r` (`7.3.8-decky-alt`) и наличие модулей Steam Deck.
5. **Не выдумывайте пакеты:** проверяйте наличие пакетов в Sisyphus командой `apt-cache policy <pkg>`.
6. **Проверка образов:** проверяйте целостность ISO скриптом `scripts/verify-iso.sh`. Проверку ОС в виртуальной машине не выполняйте.
7. **Стиль документации (ASD-STE100):** пишите на русском языке короткими предложениями до 25 слов в активном залоге.
8. **Именование ISO:** итоговый образ называется `alt-game-station-x86_64.iso` (с префиксом `alt-game-station`).
9. **Очистка `out/`:** храните в `out/` только базовый `alt-handheld-debug.iso` и актуальный `alt-game-station-x86_64.iso`; старые `.iso` удаляйте.

---

## 3. Архитектура системы и разделов

- **Файловая система установки:** `/` в `btrfs` (субтома `@` и `@home`, снимки `snapper`), `zram` (`min(ram / 2, 8192)` с `zstd`).
- **Загрузчик LiveCD:** GRUB2 (UEFI + BIOS) и Syslinux (`isolinux.cfg`), гибридный образ (`xorriso -as mkisofs -iso-level 3`).
- **Сжатие корня:** SquashFS (`-comp zstd -Xcompression-level 15 -b 1048576`).
- **Сетевое зеркало сборки:** `https://mirror.yandex.ru/altlinux` (или `https://ftp.altlinux.org/pub/distributions/ALTLinux`).

---

## 4. Ядро и аппаратная поддержка

### 4.1. Ядро `7.3.8-decky-alt`

- Источник: CachyOS `7.3.8-1` + патчи `0001-acpi-call.patch` и `0001-handheld.patch`.
- Спек сборки: [kernel-cachyos-deckify.spec](kernel-cachyos-deckify.spec) (`Version: 7.3.8`, `Release: alt`, `flavour: decky`).
- Конфигурация: `CONFIG_GENERIC_CPU=y`, `CONFIG_KERNEL_ZSTD=y`, `CONFIG_MODULE_COMPRESS_ZSTD=y`, `CONFIG_SCHED_CLASS_EXT=y`, модули Deck (`MFD_STEAMDECK`, `SENSORS_STEAMDECK`, `LEDS_STEAMDECK`, `EXTCON_STEAMDECK`).
- Параметры загрузки LiveCD: `lang=ru_RU tz=Europe/Moscow amd_iommu=off` (без `console=ttyS0` и `systemd.log_target=console`).

### 4.2. Звук Steam Deck

- **OLED (`Galileo`):** контроллер `1022:15e2` работает через `snd_sof_amd_vangogh` + `snd_soc_nau8821` + `snd_soc_max98388`.
- **Прошивки SOF:** [overlay/usr/lib/firmware/amd/sof/](overlay/usr/lib/firmware/amd/sof/) (`sof-vangogh-code.bin`, `sof-vangogh-data.bin`, `sof-vangogh.ldc`) и [sof-vangogh-nau8821-max.tplg](overlay/usr/lib/firmware/amd/sof-tplg/sof-vangogh-nau8821-max.tplg).
- **UCM2:** профиль [sof-nau8821-max](overlay/usr/share/alsa/ucm2/conf.d/sof-nau8821-max/sof-nau8821-max.conf) для OLED и [Valve-Galileo-1.conf](overlay/usr/share/alsa/ucm2/conf.d/acp5x/Valve-Galileo-1.conf) для совместимости `acp5x`.

### 4.3. Wi-Fi Steam Deck (`ath11k_pci`)

- **Адаптер:** Qualcomm QCNFA765 / QCA2066 hw2.1 (`17cb:1103`, `board_id=0x309`).
- **Прошивки:** [overlay/usr/lib/firmware/ath11k/QCA2066/hw2.1/](overlay/usr/lib/firmware/ath11k/QCA2066/hw2.1/) (`amss.bin.xz`, `board-2.bin.xz`, `m3.bin.xz` из SteamOS).
- **Сервисы и конфиги:** включены `NetworkManager.service`, `wpa_supplicant.service`, `dbus-fi.w1.wpa_supplicant1.service`; в `22-wifi-mac-addr.conf` задано `wifi.cloned-mac-address=stable-ssid`.

### 4.4. Ввод, охлаждение и системные тюнинги

- **Ввод и кнопка питания:** правила udev/hwdb в `overlay/etc/udev/` (`70-steam-jupiter-input.rules`, `99-steamdeck-controller.rules`, `70-steamos-power-button.*`) и автозагрузка `uinput.conf`.
- **Охлаждение:** `jupiter-fan-control.service` и скрипты в `overlay/usr/share/jupiter-fan-control/`.
- **Тюнинги из CachyOS и Bazzite:** `70-alt-handheld.conf` (`vm.max_map_count = 2147483642`, `bbr`, `swappiness=100`, `kernel.split_lock_mitigate=0`, `kernel.unprivileged_userns_clone=1`, `fs.inotify`), `mt7921.conf` (`disable_aspm=Y`), `btusb.conf` (`reset=1`), `99-cpu-dma-latency.rules`, `80-gpu-reset.rules` (перезапуск `sddm` при сбое GPU).

---

## 5. Состав программ

### 5.1. Устанавливаемые компоненты ([INSTALL-PACKAGES.txt](overlay/INSTALL-PACKAGES.txt))

- **Игровой стек:** `gamescope`, `gamescope-session-plus`, `gamescope-session-steam`, `i586-steam`, `steam-devices`, `gamemode`, `mangohud`, `inputplumber`.
- **Система и оптимизация:** `ananicy-cpp`, `earlyoom`, `snapper`, `btrfs-assistant`, `zram-generator`, `fwupd`, `plasma-keyboard`, `flatpak`, `plasma-discover-flatpak`, `grub-efi`, `grub-pc`, `efibootmgr`, `transmission-daemon`.
- **Рабочий стол KDE (близко к SteamOS):** `dolphin`, `konsole`, `kate`, `kwrite`, `okular`, `ark`, `gwenview`, `filelight`, `spectacle`, `plasma-systemmonitor`, `kinfocenter`, `kdeconnect`, `partitionmanager`, `plasma-discover`.
- **Терминальные утилиты:** `htop`, `btop`, `fastfetch`, `nano`, `vim-console`.
- **Исключения проекта:** `calamares` (только LiveCD), браузер `DeckyBird` (`/opt/deckybird`), `portprotonqt-git` (сборка из upstream Git, ставится из `out/rpms`; ассоциации `.exe`/`.dll` в `mimeapps.list`).

### 5.2. Удаляемые пакеты ([REMOVE-PACKAGES.txt](overlay/REMOVE-PACKAGES.txt))

- Браузер и ввод: `chromium`, `gptokeyb-handheld-control`.
- Инструменты ALT и лишние программы KDE: `xterm`, `alterator-standalone`, `alterator-notes`, `installer-distro-regular-stage2`, `branding-alt-sisyphus-indexhtml`, `indexhtml-common`, `userpasswd`, `userpasswd-common`, `altmediawriter`, `khelpcenter`, `haruna`, `kleopatra`, `kwalletmanager`, `sweeper`.
- Метапакеты и прочее: `kde`, `kde-small`, `kde-audio-player-4-qmmp`, `kde-video-player-5-haruna`, `kcalc`, `svgpart`, `kolourpaint`, `kgpg`, `kcharselect`, `kfind`, `ktimer`, `qmmp`, `gparted`, `cpu-x`, `orca`, `yelp`.

---

## 6. Настройка сессий и LiveCD

- **Пользователь и хост:** live-пользователь `deck`, имя хоста `alt` (`/etc/hostname`, `/etc/hosts`).
- **Локаль и масштаб:** `ru_RU.UTF-8`, часовой пояс `Europe/Moscow`, масштаб KDE 100% (`ScaleFactor=1` и `alt-scale-100`).
- **SDDM и автологин:** используется `SDDM` (`MinimumVT=7`), `/etc/X11/sddm/sddm.conf` очищен от дефолтов ALT ради `/etc/sddm.conf.d/autologin.conf`, `/etc/X11/sddm/Xsetup` поворачивает экран только на `Jupiter`/`Galileo`, удалён конфликтующий `getty@tty1.service.d/autologin.conf`.
- **Konsole, KWin и Steam:** профиль `ALT.profile`, светлая схема `ALTWhite`, размер окна `104x30` (`RememberWindowSize=false`, `SaveGeometryOnExit=false`), центрирование окон (`kwinrc`: `Placement=Centered`, `XwaylandEisNoPrompt=true`), отключённый бумажник (`kwalletrc`: `Enabled=false`).
- **Установщик Calamares:** запуск через `pkexec` с `QT_QPA_PLATFORM=wayland`, компактное окно `760x500` (`noexpand`), шаг `bootloader` для GRUB/EFI, таймаут `shellprocess` `300` с и слайд `show.qml` без текста.
- **Скиллы ИИ-агентов:** `alt-steam`, `alt-linux`, `alt-kde` в `/usr/share/alt-game-station/agents/skills/` со ссылками в `/etc/skel/` и `/home/deck/` (`.agents`, `.claude`, `.codex`, `.gemini/config`, `.pi/agent`, `.config/opencode`).
- **Терминал и sudo:** `fastfetch` запускается один раз в интерактивном tty (`/etc/bashrc.d/00-fastfetch.sh`); `sudo` показывает `*` (`99-pwfeedback`).
- **Первый запуск после установки:** первый вход открывает Plasma (`alt-postinstall`), второй вход включает `gamescope-session-steam` (`alt-first-boot.service`).
- **Очистка после установки:** `alt-postinstall` удаляет `calamares` и `installer-common-desktop`.
- **TorrentBird/DeckyBird:** `transmission-daemon` из Sisyphus; пользовательский unit `transmission-daemon.service` (`ExecStart=/usr/bin/transmission-daemon --foreground --config-dir %h/.config/transmission-daemon`) лежит в `/home/deck/.config/systemd/user` и `/etc/skel`, включён через `default.target.wants`; `alt-postinstall` копирует его целевому пользователю. `chrony`: `/var/lib/chrony` принадлежит `_chrony:_chrony` (исправляется в `remaster-iso.sh` и `alt-postinstall`).
- **PortProtonQt:** исправленная вёрстка берётся из upstream Git; `scripts/build-portprotonqt-rpm.sh` собирает RPM `portprotonqt-git` (версия `число_коммитов.хеш`), `remaster-iso.sh` удаляет старый `portprotonqt` и ставит новый пакет из `out/rpms`.

## 7. Сборка и проверка

### 7.1. Единый запуск со статусом в `foot`

```bash
# Полная сборка (ядро + ISO + проверка) с окном статуса в foot
bash scripts/build-release.sh --all --foot --jobs 8

# Только пересборка и проверка ISO
bash scripts/build-release.sh --iso --verify --foot
```

- Скрипт [build-release.sh](scripts/build-release.sh) пошагово собирает ядро, ISO и запускает проверку.
- Флаг `--foot` открывает окно терминала `foot` со скриптом [watch-build.sh](scripts/watch-build.sh), который показывает этап, процент и лог.

### 7.2. Сборка ядра

- Ядро собирается в контейнере `localhost/alt-kernelbuild:latest` по спеку [kernel-cachyos-deckify.spec](kernel-cachyos-deckify.spec).
- Полная инструкция приведена в [BUILD-kernel-deckify.md](BUILD-kernel-deckify.md).
- Быстрая проверка спека: `make test-build-quick IMAGE=localhost/alt-handheld-base:latest MIRROR=https://mirror.yandex.ru/altlinux`.
- Готовые пакеты ядра сохраняются в `kernel-pkg/decky-out/` (без `debuginfo`).

### 7.3. Пересборка и проверка ISO

```bash
podman run --rm --privileged \
  -v "$PWD":/work:z -v /var/tmp/remaster:/remaster \
  localhost/alt-handheld-base:latest \
  sh /work/scripts/remaster-iso.sh \
     /work/out/alt-handheld-debug.iso /work/out/alt-game-station-x86_64.iso
```

- Скрипт [remaster-iso.sh](scripts/remaster-iso.sh) обновляет параметры загрузки, пакеты, ядро, live `initrd.img`, `overlay/` и пересобирает гибридный ISO (`xorriso`).
- Не убирайте флаги `xorriso -as mkisofs` (`-partition_offset 16`, `--grub2-mbr`, `--mbr-force-bootable`, `-append_partition 2 0xef`, `-appended_part_as_gpt`), иначе пропадёт BIOS/UEFI-загрузка с USB.
- Проверка целостности ISO: `sh scripts/verify-iso.sh out/alt-game-station-x86_64.iso`.

---

## 8. Известные ограничения

- **Поддержка GPU:** образ поддерживает только GPU AMD и Intel; драйверы NVIDIA исключены.
- **Secure Boot:** ядро не подписано. При включённом Secure Boot отключите его в BIOS.
- **Первый запуск Steam и PortProton:** базовый клиент Steam предзагружен в образ (без кешей, игр и аккаунтов) и открывается без интернета; база PPDB для PortProton скачивается при первом запуске.
- **Автооткат Game Mode:** при сбое `gamescope` скрипт `gamescope-session-plus` автоматически возвращает пользователя на рабочий стол Plasma.
- **Обновление файлов пакетов:** для удаления системных приложений используйте `REMOVE-PACKAGES.txt` (`rpm -e`), а не удаление файлов.

---

## 9. Чек-лист проверки на реальном железе

Загружайтесь только с USB-носителя, чтобы сохранить данные на внутреннем диске.

- [ ] **Загрузка:** `uname -r` возвращает `7.3.8-decky-alt`, в меню GRUB передан параметр `amd_iommu=off`.
- [ ] **Модули Deck:** загружены `steamdeck_hwmon`, `mfd_steamdeck`, `hid_steam`, `ath11k_pci`, `snd_sof_amd_vangogh`.
- [ ] **Звук OLED:** динамики и разъём наушников работают (`sof-nau8821-max`).
- [ ] **Wi-Fi:** `nmcli device status` показывает `wlan0`, сети подключаются.
- [ ] **Экран и Konsole:** масштаб KDE — 100%, окно Konsole открывается размером `142x32`.
- [ ] **Меню программ:** отсутствуют лишние утилиты ALT (`acc`, `haruna`, `xterm`, `kleopatra`, `khelpcenter`, `sweeper`), присутствуют `DeckyBird` и `PortProtonQt`.
- [ ] **Установка:** Calamares устанавливает систему на выбранный диск без ошибок `premount` и `mount`.
- [ ] **Режимы:** первый вход открывает рабочий стол, второй вход запускает Game Mode, переключение работает в обе стороны.

---

## 10. Схема обновлений и открытые задачи

Выбрана гибридная схема обновлений (снимки BTRFS + собственный APT-репозиторий):
- утилита [alt-system-update](overlay/usr/local/bin/alt-system-update) создаёт снимок `snapper`, обновляет `kernel-image-decky` и пакеты (`apt-get dist-upgrade`) и проверяет `initrd`;
- кнопка обновления в игровом режиме Steam (`steamos-update`) интегрирована с `alt-system-update`;
- скрипт [build-repo.sh](scripts/build-repo.sh) формирует статический ALT APT-репозиторий в `out/repo/` через `genbasedir`;
- приоритеты собственных пакетов заданы в [alt-handheld](overlay/etc/apt/preferences.d/alt-handheld).

Реализовано (16.12.2026):
- выбор режима загрузки в `Calamares` (`packagechooser` + `contextualprocess`: Steam / KDE Plasma / PortProtonQt);
- сессия `gamescope-session-portprotonqt` в `SDDM` и `alt-session-select`;
- ядро `7.3.9-decky-alt` собрано, опубликовано в `out/repo/` и проверено обновлением на Steam Deck;
- добавлен `flatpak` + `plasma-discover-flatpak`, автозапуск `steam -silent` в KDE, `vt.global_cursor_default=0` и чистый переход по `tty7`;
- системный `overlay/` упакован в пакет `alt-handheld-config` ([alt-handheld-config.spec](alt-handheld-config.spec), [build-config-rpm.sh](scripts/build-config-rpm.sh)) для доставки новых скриптов и скиллов через `out/repo/`.

Регламент версионирования и публикации (`alt-handheld-config`):
- При каждом изменении `overlay/` и перед повторной публикацией в `out/repo/` обязательно поднимать версию или релиз (`build-config-rpm.sh <ver> <rel>`), а старый `.rpm` удалять из `out/rpms/`, иначе `apt-rpm` видит разный `BUILDTIME` у одинакового `version-release` и повторно предлагает обновление.
- На AMD APU (Steam Deck) не использовать `pcie_aspm=powersupersave` (использовать `default` в `alt-power-profile`), чтобы избегать гашения экрана в 3D-нагрузке.

Реализовано (17.12.2026):
- собран и интегрирован `steamos-manager` (`packaging/steamos-manager.spec`) для TDP, профилей GPU и меню разработчика;
- добавлены реальные хелперы без заглушек: `steamos-reset-tool`, `steamos-set-timezone`, `jupiter-biosupdate`, `trim-devices.sh`, `format-device.sh`;
- добавлен `alt-add-to-steam` (Dolphin → Steam через CEF API `SharedJSContext` без перезапуска, fallback в `shortcuts.vdf`, `.cef-enable-remote-debugging`);
- включены иконки `.exe` (`icoextract-thumbnailer` + `windowsexethumbnail` в `kdeglobals`) и русифицированный `fastfetch` с возрастом ОС, аптаймом и датой обновления;
- добавлены оптимизации: `90-wifi-hardening`, `alt-fix-sleep-lag`, `99-alt-gaming.rules`, `alt-power-profile` (`default` ASPM), `60-nofile.conf` (`1048576`), `blacklist-watchdog.conf`, `50-size-limit.conf`, `40-hpet-permissions.rules`, `zswap.conf`;
- настроена чистая загрузка и смена режимов: родной логотип BIOS (`UseFirmwareBackground=true`), `video=eDP-1:panel_orientation=right_side_up`, `alt-quiet-shutdown.service`, `no-retain-splash.conf`;
- в `remaster-iso.sh` добавлен `apt-get dist-upgrade` перед установкой пакетов, в `INSTALL-PACKAGES.txt` добавлены 32-битные библиотеки Mesa, Vulkan, `i586-mangohud`, `pkexec`, `fuse`, `ffmpegthumbs`, `kdegraphics-thumbnailers`, `winetricks`, `cabextract`, `mesa-demos`, `gst-plugins-good1.0`, `gst-plugins-ugly1.0`, `kio-admin`, `gtk-theme-breeze`;
- в `base/portprotonqt/` подготовлены офлайн-данные `PortProtonQt` (`PROTON_LG_10-30`, префиксы `DEFAULT` и `DOTNET`, рантаймы), которые `remaster-iso.sh` копирует в образ, а `alt-postinstall` адаптирует под имя пользователя;
- в `remaster-iso.sh` сжатие SquashFS переведено на `zstd` (`-comp zstd -Xcompression-level 15 -b 1048576`) для стабильной и быстрой упаковки больших образов;
- добавлена обёртка `overlay/usr/local/sbin/apt-get`, автоматически включающая `systemd-inhibit --what=idle:sleep:shutdown` на время `apt-get dist-upgrade` и `upgrade`;
- обновлён `DeckyBird` (`overlay/opt/deckybird/DeckyBird.AppImage`) до версии `2026.51.0.2`, а также упакован в отдельный RPM-пакет `deckybird` ([packaging/deckybird.spec](packaging/deckybird.spec), [scripts/build-deckybird-rpm.sh](scripts/build-deckybird-rpm.sh)) с зависимостью в `alt-handheld-config` для обновлений через `out/repo/`.

---

## 11. Файлы проекта

- [kernel-cachyos-deckify.spec](kernel-cachyos-deckify.spec) — RPM-спек ядра `7.3.8-decky-alt`.
- [BUILD-kernel-deckify.md](BUILD-kernel-deckify.md) — инструкция сборки ядра `7.3.8-decky-alt`.
- [AUTOHANDHELD.md](AUTOHANDHELD.md) — регламент и архитектура проекта.
- [Makefile](Makefile) — цели `test-build` и `test-build-quick`.
- [scripts/build-release.sh](scripts/build-release.sh) — единый скрипт полной сборки с окном статуса в `foot`.
- [scripts/build-repo.sh](scripts/build-repo.sh) — генерация статического ALT APT-репозитория в `out/repo/`.
- [scripts/watch-build.sh](scripts/watch-build.sh) — монитор прогресса сборки для терминала `foot`.
- [scripts/remaster-iso.sh](scripts/remaster-iso.sh) — сборка live/устанавливаемого ISO.
- [scripts/verify-iso.sh](scripts/verify-iso.sh) — проверка структуры и состава ISO.
- [packaging/portprotonqt-git.spec](packaging/portprotonqt-git.spec) — RPM-спек `portprotonqt-git` из upstream Git.
- [scripts/build-portprotonqt-rpm.sh](scripts/build-portprotonqt-rpm.sh) — сборка RPM `portprotonqt-git` в `out/rpms/`.
- [tools/fastshot/README.md](tools/fastshot/README.md) — FastShot: скриншоты Steam Deck по SSH (Steam и PortProton).
- [overlay/INSTALL-PACKAGES.txt](overlay/INSTALL-PACKAGES.txt) — список устанавливаемых пакетов.
- [overlay/REMOVE-PACKAGES.txt](overlay/REMOVE-PACKAGES.txt) — список удаляемых пакетов.
