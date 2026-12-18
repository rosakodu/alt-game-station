# FastShot

FastShot снимает экран Steam Deck по SSH. В игровом режиме Steam он добавляет в кадр открытое меню быстрого доступа (QAM) или главное меню Steam. В игровом режиме PortProton снимает экран через `gamescopectl` (gamescope).

В Omarchy снимок сохраняется в `~/Pictures/SteamDeck_Screenshots/`, копируется в буфер обмена как PNG и появляется в уведомлении с миниатюрой, разрешением и размером файла. **Open** открывает файл в системном просмотрщике, **Edit** — в редакторе Omasnap.

## Запуск

Из папки проекта выполните `./fastshot.py`. На ПК нужны Python с Pillow, SSH и `wl-copy`. На Steam Deck нужны работающий доступ по SSH, Python с `aiohttp`, а для игрового режима PortProton — `gamescopectl`.

| Параметр | Действие |
| --- | --- |
| `--host` | Имя или IP Steam Deck, по умолчанию `steamdeck.local` |
| `--user` | Пользователь SSH, по умолчанию `deck` |
| `--key` | Путь к SSH-ключу (по умолчанию используется SSH config и агент) |
| `-o`, `--output` | Путь к PNG |
| `--open` | Сразу открыть снимок в просмотрщике |
| `--no-copy` | Отключить копирование в буфер |
| `--no-notify` | Отключить уведомление |

## Виджет в трее Omarchy

В раскрывающемся трее нажмите значок камеры **FastShot**. Пока идёт захват, вместо камеры видны часы. По умолчанию виджет подключается к `steamdeck.local`. Если mDNS не работает, укажите IP консоли командой `omarchy bar set local.fastshot host <IP> --section tray`.

Чтобы установить виджет, выполните из папки проекта:

```bash
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/local.fastshot"
mkdir -p "$plugin_dir"
cp -R omarchy/local.fastshot/. "$plugin_dir/"
ln -sfn "$PWD/fastshot.py" "$plugin_dir/fastshot.py"
omarchy-shell shell rescanPlugins
omarchy plugin enable local.fastshot --section tray
```

Если Omarchy ещё не обнаружила виджет, повторите команду `omarchy plugin enable` через секунду.
