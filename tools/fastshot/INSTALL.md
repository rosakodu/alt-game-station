# Установка FastShot на другом ПК

FastShot снимает экран Steam Deck по SSH. На ПК с Omarchy скрипт сохраняет PNG, копирует его в буфер обмена и показывает уведомление с кнопками **Open** и **Edit**. Виджет **FastShot** запускает захват из раскрывающегося трея Omarchy.

## Для помощника, который устанавливает FastShot

Выполняй команды в сессии пользователя на целевом ПК. Распакуй архив и открой папку `FastShot`. Если виджет с идентификатором `local.fastshot` уже есть, сначала проверь его файлы и сохрани резервную копию существующей установки. Используй SSH-настройки и адрес Steam Deck с целевого ПК.

### 1. Проверь зависимости и соединение

На ПК с Omarchy при необходимости установи пакеты:

```bash
omarchy pkg add python python-pillow openssh wl-clipboard omasnap
```

На Steam Deck должен работать SSH. Для скрипта нужны Python 3 и модуль `aiohttp` на Steam Deck. Игровой режим Steam использует локальный интерфейс CEF Remote Debugging Steam на консоли. Для игрового режима PortProton используется `gamescopectl` (gamescope). Для захвата рабочего стола SteamOS требуется подходящая утилита на самой консоли, например Spectacle или grim.

Проверь вход по существующему ключу и импорт модуля:

```bash
ssh -o BatchMode=yes -o ConnectTimeout=4 deck@steamdeck.local 'python3 -c "import aiohttp"'
```

Если имя `steamdeck.local` не разрешается, возьми IP из сетевых настроек Steam Deck и используй его в командах. Если SSH ещё не настроен, настрой доступ с целевого ПК. На Steam Deck переносится только публичный ключ этого ПК. При первом подключении сверяй отпечаток ключа хоста.

### 2. Установи и включи виджет

Выполни из распакованной папки `FastShot`:

```bash
omarchy plugin validate omarchy/local.fastshot
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/local.fastshot"
mkdir -p "$plugin_dir/i18n"
install -m 644 omarchy/local.fastshot/manifest.json omarchy/local.fastshot/BarWidget.qml "$plugin_dir/"
install -m 644 omarchy/local.fastshot/i18n/*.json "$plugin_dir/i18n/"
install -m 755 fastshot.py "$plugin_dir/fastshot.py"
omarchy-shell shell rescanPlugins
omarchy plugin enable local.fastshot --section tray
```

Если команда включения сообщает, что виджет ещё неизвестен, дождись его появления в `omarchy plugin list` и повтори команду. Активная сессия Omarchy с поддержкой виджетов Quickshell и уведомлений с действиями нужна для проверки интерфейса.

Если используешь IP вместо стандартного имени, подставь его вместо `АДРЕС`:

```bash
omarchy bar set local.fastshot host АДРЕС --section tray
```

### 3. Проверь результат

Открой трей и нажми значок камеры FastShot. Проверь, что PNG появился в `~/Pictures/SteamDeck_Screenshots/`, вставляется из буфера обмена и обе кнопки уведомления работают. **Open** открывает снимок в просмотрщике, **Edit** — в Omasnap.

Для проверки захвата из терминала без изменения буфера и показа уведомления:

```bash
python3 "$plugin_dir/fastshot.py" --no-copy --no-notify
```

При необходимости добавь `--host АДРЕС`. Все параметры доступны через `--help`. Если тест не проходит, сообщи пользователю конкретную ошибку подключения, сохранения или запуска виджета.
