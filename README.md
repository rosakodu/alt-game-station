# ALT Game Station

**ALT Game Station** — игровой дистрибутив на базе ALT Linux Sisyphus для портативных консолей и игровых ПК.

## Основные возможности

- **Два режима работы:** Игровой режим (`gamescope-session-steam`, `gamescope-session-portprotonqt`) и Рабочий стол (KDE Plasma Wayland).
- **Поддержка устройств:** Steam Deck (LCD и OLED), ASUS ROG Ally / Ally X, Lenovo Legion Go, MSI Claw, GPD Win, OneXPlayer и игровые ПК.
- **Офлайн-готовность:** предзагруженные `PROTON_LG`, рантаймы и префиксы `DEFAULT` / `DOTNET` в `PortProtonQt`, 32-битные библиотеки `i586-*` Mesa и Vulkan.
- **Безопасная установка и обновления:** корневая ФС `btrfs` (`@` и `@home`), снимки `snapper`, утилита `alt-system-update` и установщик Calamares.

## Аппаратные модули и прошивки

- **Ядро `-decky-alt`:** на базе ядра CachyOS с патчами `0001-handheld.patch`, `0001-acpi-call.patch`, `sched-ext` (`CONFIG_SCHED_CLASS_EXT=y`) и сжатием `zstd`.
- **Звук Steam Deck (LCD и OLED):** прошивки AMD SOF (`sof-vangogh-*`), топология `sof-vangogh-nau8821-max.tplg`, профили ALSA UCM2 (`sof-nau8821-max`, `Valve-Galileo-1.conf`).
- **Wi-Fi и Bluetooth:** прошивки `ath11k` QCA2066 `hw2.1`, профили стабильного MAC (`22-wifi-mac-addr.conf`), отключение ASPM для `mt7921` и сброс `btusb` при загрузке.
- **Ввод и питание:** `inputplumber`, правила `udev` (`70-steam-jupiter-input.rules`, `99-steamdeck-controller.rules`, `70-steamos-power-button.*`), управление вентилятором `jupiter-fan-control`.
- **Контроль TDP и GPU:** нативный `steamos-manager` и реальные системные хелперы (`steamos-reset-tool`, `steamos-set-timezone`, `jupiter-biosupdate`, `trim-devices.sh`, `format-device.sh`).

## Системные оптимизации и исправления

- **Производительность (CachyOS / Bazzite):** `70-alt-handheld.conf` (`vm.max_map_count = 2147483642`, TCP `BBR`, `swappiness=100`, `kernel.split_lock_mitigate=0`), `99-cpu-dma-latency.rules`, `40-hpet-permissions.rules`, `60-nofile.conf` (`1048576`), `ananicy-cpp`, `earlyoom`, `zram` + `zswap`.
- **Стабильность в играх и сне (CachyOS / SDH):** безопасный профиль PCIe ASPM (`default` в `alt-power-profile`), исправление лагов после сна (`alt-fix-sleep-lag`), усиление Wi-Fi и отключение `power_save` (`90-wifi-hardening`), перезапуск SDDM при сбросе GPU (`80-gpu-reset.rules`), запрет сна на время `apt-get dist-upgrade` (`systemd-inhibit`).
- **Чистая загрузка:** родной логотип BIOS (`UseFirmwareBackground=true`), ориентация экрана `right_side_up`, тихое выключение и переключение сессий (`alt-quiet-shutdown.service`, `no-retain-splash.conf`).
- **Интеграция рабочего стола:** добавление `.exe` и программ в Steam без перезапуска через CEF API (`alt-add-to-steam` + fallback в `shortcuts.vdf`), иконки `.exe` (`icoextract-thumbnailer`) и видео (`ffmpegthumbs`), браузер `DeckyBird` с обновлениями через APT-репозиторий, русифицированный `fastfetch`.

## Структура репозитория

- `overlay/` — системные конфиги, правила `udev`, прошивки, скрипты сессий и списки пакетов.
- `packaging/` — RPM-спеки дополнительных компонентов (`steamos-manager`, `deckybird`, `kernel-image-cachyos-deckify`).
- `scripts/` — скрипты сборки пакетов, APT-репозитория, ядра, ISO-образа и проверки.
- `tools/fastshot/` — FastShot: скриншоты Steam Deck по SSH из Omarchy (Steam QAM/MainMenu и игровой режим PortProton через gamescope).
- `mkimage/` — профиль генерации базового образа.

## Документация

- [AGENTS.md](AGENTS.md) — главный регламент для агентов и разработчиков.
- [AUTOHANDHELD.md](AUTOHANDHELD.md) — подробная архитектура системы и сборка ISO.
- [BUILD-kernel-deckify.md](BUILD-kernel-deckify.md) — инструкция по сборке ядра.
- [CONTRIBUTING.md](CONTRIBUTING.md) — руководство для контрибьюторов.
- [tools/fastshot/README.md](tools/fastshot/README.md) — FastShot: скриншоты Steam Deck по SSH для разработчиков.

## Авторы и благодарности

- **Автор и мейнтейнер проекта:** [rosakodu](https://github.com/rosakodu)
- **Используемые проекты и апстрим-разработки:**
  - **ALT Linux Team** — базовая платформа `ALT Linux Sisyphus` и инструментарий пакетирования.
  - **Valve / SteamOS** — `steamos-manager`, `gamescope`, `gamescope-session`, прошивки и утилиты Steam Deck.
  - **CachyOS** — ядро с патчами `handheld`, системные тюнинги и оптимизации планировщика.
  - **Bazzite (Universal Blue)** — архитектура `gamescope-session-plus` и интеграция игровых режимов.
  - **Steam Deck Helper / SDH** ([allians00758](https://github.com/allians00758/steam_deck_helper_library), `steamdeckbase.org`) — фиксы стабильности Wi-Fi и выхода из сна.
  - **PortProton / PortProtonQt** — среда запуска Windows-игр и приложений.
  - **DeckyBird** ([Kowalski-coder](https://github.com/Kowalski-coder/DeckyBird)) — браузер для игрового режима.
  - **InputPlumber** — драйвер и унификация контроллеров портативных консолей.
