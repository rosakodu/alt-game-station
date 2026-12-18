#!/usr/bin/env python3
"""
FastScreenShot - Fast screenshot tool for Steam Deck via SSH & CEF Remote Debugging.
Captures the main screen and overlays QAM (Quick Access Menu) or MainMenu if open.
"""

import os
import sys
import json
import base64
import argparse
import shutil
import subprocess
from io import BytesIO
from datetime import datetime
from PIL import Image

DEFAULT_HOST = "steamdeck.local"

REMOTE_SCRIPT = """
import asyncio, aiohttp, base64, glob, json, os, shutil, subprocess, sys, tempfile, time

async def snap(session, tab):
    if not tab:
        return None
    try:
        ws_url = tab.get("webSocketDebuggerUrl")
        async with session.ws_connect(ws_url, timeout=2.5) as ws:
            msg = {"id": 1, "method": "Page.captureScreenshot", "params": {"format": "png", "fromSurface": True}}
            await ws.send_str(json.dumps(msg))
            resp = await asyncio.wait_for(ws.receive_json(), timeout=3.5)
            return resp.get("result", {}).get("data")
    except Exception:
        return None

def _desktop_env():
    env = os.environ.copy()
    uid = os.getuid()
    runtime_dir = env.get("XDG_RUNTIME_DIR") or f"/run/user/{uid}"
    env["XDG_RUNTIME_DIR"] = runtime_dir
    if "WAYLAND_DISPLAY" not in env:
        sockets = sorted(glob.glob(os.path.join(runtime_dir, "wayland-*")))
        sockets = [s for s in sockets if not s.endswith(".lock")]
        if sockets:
            env["WAYLAND_DISPLAY"] = os.path.basename(sockets[0])
    if "DISPLAY" not in env:
        x_sockets = sorted(glob.glob("/tmp/.X11-unix/X*"))
        if x_sockets:
            num = os.path.basename(x_sockets[0])[1:]
            env["DISPLAY"] = f":{num}"
        else:
            env["DISPLAY"] = ":0"
    return env

def _gamescope_display(env):
    runtime_dir = env.get("XDG_RUNTIME_DIR") or ""
    names = []
    for path in sorted(glob.glob(os.path.join(runtime_dir, "gamescope-*"))):
        name = os.path.basename(path)
        if name.endswith(".lock") or name.endswith("-ei") or name.startswith("gamescope-limiter"):
            continue
        names.append(name)
    if "gamescope-0" in names:
        return "gamescope-0"
    return names[0] if names else None

def capture_gamescope():
    env = _desktop_env()
    display = _gamescope_display(env)
    if not display or not shutil.which("gamescopectl"):
        return None
    env["GAMESCOPE_WAYLAND_DISPLAY"] = display
    env["WAYLAND_DISPLAY"] = display
    fd, tmp_path = tempfile.mkstemp(prefix="fastshot_", suffix=".png")
    os.close(fd)
    try:
        os.unlink(tmp_path)
        res = subprocess.run(
            ["gamescopectl", "screenshot", tmp_path],
            env=env, capture_output=True, text=True, timeout=8
        )
        if res.returncode != 0:
            return None
        # Gamescope writes the PNG asynchronously; wait for a complete file.
        for _ in range(40):
            if os.path.exists(tmp_path):
                with open(tmp_path, "rb") as f:
                    data = f.read()
                if data[:8] == bytes.fromhex("89504e470d0a1a0a") and b"IEND" in data[-16:]:
                    return {"mode": "gamescope", "desktop": base64.b64encode(data).decode("ascii")}
            time.sleep(0.25)
        return None
    except Exception:
        return None
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

def capture_desktop():
    gamescope = capture_gamescope()
    if gamescope:
        return gamescope
    env = _desktop_env()
    fd, tmp_path = tempfile.mkstemp(prefix="fastshot_", suffix=".png")
    os.close(fd)
    try:
        cmds = []
        if shutil.which("spectacle"):
            cmds.append(["spectacle", "-b", "-n", "-o", tmp_path])
        if env.get("WAYLAND_DISPLAY") and shutil.which("grim"):
            cmds.append(["grim", tmp_path])
        if shutil.which("scrot"):
            cmds.append(["scrot", "-o", tmp_path])
        if shutil.which("import"):
            cmds.append(["import", "-window", "root", tmp_path])

        for cmd in cmds:
            try:
                res = subprocess.run(cmd, env=env, capture_output=True, timeout=8)
                if res.returncode == 0 and os.path.exists(tmp_path) and os.path.getsize(tmp_path) > 0:
                    with open(tmp_path, "rb") as f:
                        return {"mode": "desktop", "desktop": base64.b64encode(f.read()).decode("ascii")}
            except Exception:
                continue
        return {"error": "No screenshot tool succeeded (tried gamescopectl, spectacle, grim, scrot, import)"}
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

async def main():
    tabs = None
    async with aiohttp.ClientSession() as s:
        try:
            async with s.get("http://127.0.0.1:8080/json", timeout=1.5) as r:
                tabs = await r.json()
        except Exception:
            tabs = None

        if tabs:
            bg_tab, qam_tab, menu_tab = None, None, None
            for t in tabs:
                title = t.get("title", "")
                if "Big Picture" in title:
                    bg_tab = t
                elif "QuickAccess" in title:
                    qam_tab = t
                elif "MainMenu" in title:
                    menu_tab = t

            if bg_tab:
                bg, qam, menu = await asyncio.gather(
                    snap(s, bg_tab),
                    snap(s, qam_tab),
                    snap(s, menu_tab)
                )
                sys.stdout.write(json.dumps({"mode": "gaming", "bg": bg, "qam": qam, "menu": menu}))
                return

    sys.stdout.write(json.dumps(capture_desktop()))

asyncio.run(main())
"""

def copy_image(path):
    try:
        with open(path, "rb") as image:
            subprocess.run(["wl-copy", "--type", "image/png"], stdin=image, check=True)
    except (OSError, subprocess.CalledProcessError) as error:
        print(f"Could not copy screenshot: {error}", file=sys.stderr)
        return False
    return True


def translate(key, default):
    if shutil.which("omarchy-i18n"):
        result = subprocess.run(["omarchy-i18n", key], capture_output=True, text=True)
        if result.returncode == 0 and result.stdout.strip():
            return result.stdout.strip()
    return default


def notify_screenshot(path, size, copied):
    title = (
        translate("capture.screenshotSavedCopied", "Screenshot saved and copied")
        if copied else translate("capture.screenshotSaved", "Screenshot saved")
    )
    width, height = size
    body = f"{width:,} × {height:,} · {os.path.getsize(path) / 1000:,.1f} kB"
    try:
        if shutil.which("omarchy") and shutil.which("omasnap"):
            subprocess.run([
                "omarchy", "notification", "send", "--app-name", "FastShot",
                "--image", path, title, body,
                "--action", translate("capture.screenshotOpen", "Open"), "xdg-open",
                "--action", translate("capture.screenshotEdit", "Edit"), "omasnap", "--file",
                "--with", path,
            ], check=True)
        else:
            subprocess.run(["notify-send", "-a", "FastShot", "-i", path, title, body], check=True)
    except (OSError, subprocess.CalledProcessError) as error:
        print(f"Could not show screenshot notification: {error}", file=sys.stderr)


def capture_via_ssh(host, user="deck", key=None):
    key_path = os.path.expanduser(key) if key else None
    ssh_cmd = [
        "ssh",
        "-o", "BatchMode=yes",
        "-o", "ConnectTimeout=4",
        "-o", "StrictHostKeyChecking=accept-new"
    ]
    if key_path and os.path.exists(key_path):
        ssh_cmd.extend(["-i", key_path])
    ssh_cmd.extend([f"{user}@{host}", "python3", "-"])

    print(f"Connecting to Steam Deck ({user}@{host})...")
    try:
        proc = subprocess.run(
            ssh_cmd,
            input=REMOTE_SCRIPT,
            text=True,
            capture_output=True,
            check=True,
            timeout=45,
        )
    except subprocess.CalledProcessError as e:
        print(f"Error connecting to Steam Deck: {e.stderr.strip()}", file=sys.stderr)
        return None
    except (OSError, subprocess.TimeoutExpired) as e:
        print(f"Error capturing Steam Deck: {e}", file=sys.stderr)
        return None

    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError:
        print(f"Invalid response from Steam Deck: {proc.stdout}", file=sys.stderr)
        return None


def take_screenshot(host=DEFAULT_HOST, user="deck", key=None, output_path=None, copy_clipboard=True, notify=True, open_image=False):
    data = capture_via_ssh(host, user, key)

    if data is None:
        return None

    if "error" in data:
        print(f"Steam Deck error: {data['error']}", file=sys.stderr)
        return None

    mode = data.get("mode", "gaming")
    if mode in ("desktop", "gamescope"):
        if mode == "gamescope":
            print("Detected mode: PortProton Gaming Mode (gamescope)")
        else:
            print("Detected mode: Desktop Mode")
        desktop_b64 = data.get("desktop")
        if not desktop_b64:
            print("Error: Could not capture screen", file=sys.stderr)
            return None
        final_img = Image.open(BytesIO(base64.b64decode(desktop_b64))).convert("RGB")
    else:
        print("Detected mode: Gaming Mode")
        bg_b64 = data.get("bg")
        if not bg_b64:
            print("Error: Could not capture Big Picture surface", file=sys.stderr)
            return None

        bg_img = Image.open(BytesIO(base64.b64decode(bg_b64))).convert("RGB")
        final_img = bg_img.copy()

        # Overlay QAM menu if open
        qam_b64 = data.get("qam")
        if qam_b64:
            try:
                qam_img = Image.open(BytesIO(base64.b64decode(qam_b64))).convert("RGBA")
                # The active drawer occupies the left ~470px of the QuickAccess surface
                drawer = qam_img.crop((0, 0, min(470, qam_img.width), qam_img.height))
                # Place on the right edge of screen, below the top bar (y=60)
                x_pos = final_img.width - drawer.width
                final_img.paste(drawer, (x_pos, 60), drawer)
                print("Included QAM (Quick Access Menu) overlay.")
            except Exception as ex:
                print(f"Warning: Failed to composite QAM: {ex}", file=sys.stderr)

        # Overlay Main Menu if open
        menu_b64 = data.get("menu")
        if menu_b64 and not qam_b64:
            try:
                menu_img = Image.open(BytesIO(base64.b64decode(menu_b64))).convert("RGBA")
                drawer = menu_img.crop((0, 0, min(470, menu_img.width), menu_img.height))
                final_img.paste(drawer, (0, 60), drawer)
                print("Included Main Menu overlay.")
            except Exception as ex:
                print(f"Warning: Failed to composite Main Menu: {ex}", file=sys.stderr)

    # Determine output path
    if not output_path:
        out_dir = os.path.expanduser("~/Pictures/SteamDeck_Screenshots")
        os.makedirs(out_dir, exist_ok=True)
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
        output_path = os.path.join(out_dir, f"steamdeck_{timestamp}.png")
    else:
        output_path = os.path.expanduser(output_path)
        os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)

    output_path = os.path.abspath(output_path)
    final_img.save(output_path, "PNG")
    print(f"Screenshot saved: {output_path}")

    copied = copy_clipboard and copy_image(output_path)
    if copied:
        print("Copied to clipboard (image/png).")
    if notify:
        notify_screenshot(output_path, final_img.size, copied)

    # Open in image viewer
    if open_image:
        try:
            subprocess.Popen(["xdg-open", output_path])
        except Exception:
            pass

    return output_path

def main():
    parser = argparse.ArgumentParser(description="Capture Steam Deck screen with QAM/MainMenu overlays.")
    parser.add_argument("--host", default=DEFAULT_HOST, help=f"Steam Deck hostname or IP (default: {DEFAULT_HOST})")
    parser.add_argument("--user", default="deck", help="SSH user (default: deck)")
    parser.add_argument("--key", default=None, help="SSH key path (default: SSH config/agent)")
    parser.add_argument("-o", "--output", help="Output file path (default: ~/Pictures/SteamDeck_Screenshots/...)")
    parser.add_argument("--no-copy", action="store_true", help="Do not copy image to clipboard")
    parser.add_argument("--no-notify", action="store_true", help="Do not send desktop notification")
    parser.add_argument("--open", action="store_true", help="Open image in default viewer after capture")

    args = parser.parse_args()
    path = take_screenshot(
        host=args.host,
        user=args.user,
        key=args.key,
        output_path=args.output,
        copy_clipboard=not args.no_copy,
        notify=not args.no_notify,
        open_image=args.open
    )
    return 0 if path else 1

if __name__ == "__main__":
    sys.exit(main())
