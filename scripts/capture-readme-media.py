#!/usr/bin/env python3
"""Capture fresh showroom screenshots and an interactive demo video for README.md."""

import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS_DIR = os.path.join(ROOT, "docs")
SHOWROOM_BIN = os.path.join(ROOT, "build", "showroom")
PORT = 17429


class CtlClient:
    def __init__(self, port: int):
        self.port = port

    def send(self, obj: dict, timeout: float = 15.0) -> dict:
        with socket.create_connection(("127.0.0.1", self.port), timeout=timeout) as sock:
            sock.settimeout(timeout)
            sock.sendall((json.dumps(obj) + "\n").encode())
            buf = b""
            while b"\n" not in buf:
                chunk = sock.recv(65536)
                if not chunk:
                    break
                buf += chunk
        res = json.loads(buf.decode().splitlines()[0])
        if not res.get("ok", True):
            raise RuntimeError(f"control error for {obj}: {res}")
        return res

    def wait_ready(self):
        for _ in range(100):
            try:
                self.send({"cmd": "ping"}, timeout=2.0)
                return
            except OSError:
                time.sleep(0.1)
        raise RuntimeError("showroom control port did not become ready")


def launch_showroom(scale: float, width: int = 1280, height: int = 800):
    env = dict(
        os.environ,
        VUI_HIDDEN="1",
        VUI_QUIET="1",
        VUI_SCALE=f"{scale:.2f}",
        VUI_SIZE=f"{width}x{height}",
        VUI_PORT=str(PORT),
    )
    proc = subprocess.Popen(
        [SHOWROOM_BIN],
        env=env,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    ctl = CtlClient(PORT)
    ctl.wait_ready()
    return proc, ctl


def stop_showroom(proc, ctl: CtlClient):
    try:
        ctl.send({"cmd": "quit"}, timeout=3.0)
    except Exception:
        pass
    try:
        proc.wait(timeout=8.0)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()


def scroll_to_heading(ctl: CtlClient, heading: str, top_pad: int = 44) -> float:
    """Scroll showroom content so the given heading sits near the top of the pane."""
    ctl.send({"cmd": "scroll_content", "y": 0})
    ctl.send({"cmd": "settle"})
    res = ctl.send({"cmd": "find", "text": heading, "exact": True})
    if not res.get("found"):
        return 0.0
    # Top bar height is 56px; content pane starts at y=56.
    y = max(0.0, float(res["y"]) - 56.0 - float(top_pad))
    ctl.send({"cmd": "scroll_content", "y": y})
    ctl.send({"cmd": "settle"})
    return y


def click_center(ctl: CtlClient, text: str, exact: bool = True, dx: float = 0.0, dy: float = 0.0):
    res = ctl.send({"cmd": "find", "text": text, "exact": exact})
    if not res.get("found"):
        raise RuntimeError(f"text not found: {text!r}")
    ctl.send({
        "cmd": "click",
        "x": float(res["x"]) + float(res["w"]) * 0.5 + dx,
        "y": float(res["y"]) + float(res["h"]) * 0.5 + dy,
    })


def capture_screenshots():
    proc, ctl = launch_showroom(scale=1.5, width=1280, height=800)
    try:
        # 1. Light mode: showcase page (buttons, badges, sidebar with new sections)
        ctl.send({"cmd": "dark", "on": False})
        ctl.send({"cmd": "nav", "page": "showcase"})
        ctl.send({"cmd": "settle"})
        ctl.send({"cmd": "move", "x": 2, "y": 2})
        ctl.send({"cmd": "wait", "frames": 4})
        ctl.send({"cmd": "screenshot", "path": os.path.join(DOCS_DIR, "showroom-light.png")})

        # 2. Dark mode: interactive forms page with focus ring, caret, and selected text
        ctl.send({"cmd": "dark", "on": True})
        ctl.send({"cmd": "nav", "page": "forms"})
        ctl.send({"cmd": "settle"})
        scroll_to_heading(ctl, "Complete interactive form", top_pad=32)
        click_center(ctl, "e.g. synth-tracker", exact=True)
        ctl.send({"cmd": "type", "text": "vinland-studio"})
        for _ in range(6):
            ctl.send({"cmd": "key", "key": "left", "mods": "shift"})
        ctl.send({"cmd": "wait", "frames": 4})
        ctl.send({"cmd": "screenshot", "path": os.path.join(DOCS_DIR, "showroom-dark.png")})

        # 3. Dark mode: Canvas & charts page
        ctl.send({"cmd": "nav", "page": "canvas"})
        ctl.send({"cmd": "settle"})
        scroll_to_heading(ctl, "Frequency response", top_pad=32)
        ctl.send({"cmd": "wait", "frames": 4})
        ctl.send({"cmd": "screenshot", "path": os.path.join(DOCS_DIR, "showroom-canvas.png")})

        # 4. Dark mode: Game UI page
        ctl.send({"cmd": "nav", "page": "game-ui"})
        ctl.send({"cmd": "settle"})
        scroll_to_heading(ctl, "An RTS command console", top_pad=32)
        ctl.send({"cmd": "wait", "frames": 4})
        ctl.send({"cmd": "screenshot", "path": os.path.join(DOCS_DIR, "showroom-game-ui.png")})
    finally:
        stop_showroom(proc, ctl)


def capture_video():
    frames_dir = tempfile.mkdtemp(prefix="vui-readme-frames-")
    proc, ctl = launch_showroom(scale=1.0, width=1280, height=800)
    idx = 0

    def snap(count: int = 1, frames_between: int = 2):
        nonlocal idx
        for _ in range(count):
            idx += 1
            ctl.send({"cmd": "wait", "frames": frames_between})
            ctl.send({"cmd": "screenshot", "path": os.path.join(frames_dir, f"frame_{idx:04d}.png")})

    def smooth_scroll(start_y: float, end_y: float, steps: int = 12):
        for s in range(1, steps + 1):
            t = s / steps
            # smoothstep easing
            e = t * t * (3.0 - 2.0 * t)
            ctl.send({"cmd": "scroll_content", "y": start_y + (end_y - start_y) * e})
            snap(1, frames_between=1)

    try:
        # Scene 1: Introduction (light mode)
        ctl.send({"cmd": "dark", "on": False})
        ctl.send({"cmd": "nav", "page": "introduction"})
        ctl.send({"cmd": "settle"})
        snap(10, frames_between=2)
        smooth_scroll(0.0, 220.0, steps=10)
        snap(8, frames_between=2)

        # Scene 2: Open Ctrl+K Search Palette, filter to "forms", press Return
        click_center(ctl, "Search docs", exact=False)
        snap(6, frames_between=2)
        for ch in "forms":
            ctl.send({"cmd": "type", "text": ch})
            snap(3, frames_between=1)
        snap(6, frames_between=2)
        ctl.send({"cmd": "key", "key": "return"})
        ctl.send({"cmd": "settle"})
        snap(8, frames_between=2)

        # Scene 3: Forms & inputs interaction (typing, selection, checkbox/toggle, slider)
        scroll_to_heading(ctl, "Text inputs out of the box", top_pad=32)
        snap(6, frames_between=2)
        click_center(ctl, "Full name", exact=True)
        for ch in "Ada Lovelace":
            ctl.send({"cmd": "type", "text": ch})
            snap(1, frames_between=1)
        snap(4, frames_between=2)
        for _ in range(8):
            ctl.send({"cmd": "key", "key": "left", "mods": "shift"})
            snap(1, frames_between=1)
        snap(8, frames_between=2)

        y_form = scroll_to_heading(ctl, "Complete interactive form", top_pad=32)
        snap(6, frames_between=2)
        click_center(ctl, "Release alerts", exact=True)
        snap(4, frames_between=2)
        click_center(ctl, "Public listing", exact=True)
        snap(6, frames_between=2)

        # Scene 4: Switch to Dark mode and browse Showcase
        ctl.send({"cmd": "dark", "on": True})
        ctl.send({"cmd": "nav", "page": "showcase"})
        ctl.send({"cmd": "settle"})
        snap(10, frames_between=2)
        smooth_scroll(0.0, 420.0, steps=14)
        snap(8, frames_between=2)

        # Scene 5: Canvas & charts in dark mode
        ctl.send({"cmd": "nav", "page": "canvas"})
        ctl.send({"cmd": "settle"})
        snap(4, frames_between=2)
        y_canvas = scroll_to_heading(ctl, "Frequency response", top_pad=32)
        y_dials = scroll_to_heading(ctl, "Dials", top_pad=32)
        ctl.send({"cmd": "scroll_content", "y": 0})
        ctl.send({"cmd": "settle"})
        smooth_scroll(0.0, y_canvas, steps=10)
        snap(10, frames_between=2)
        smooth_scroll(y_canvas, y_dials, steps=10)
        snap(8, frames_between=2)

        # Scene 6: Game UI in dark mode
        ctl.send({"cmd": "nav", "page": "game-ui"})
        ctl.send({"cmd": "settle"})
        snap(4, frames_between=2)
        y_game = scroll_to_heading(ctl, "An RTS command console", top_pad=32)
        y_orbs = scroll_to_heading(ctl, "Orb gauges", top_pad=32)
        ctl.send({"cmd": "scroll_content", "y": 0})
        ctl.send({"cmd": "settle"})
        smooth_scroll(0.0, y_game, steps=10)
        snap(12, frames_between=2)
        smooth_scroll(y_game, y_orbs, steps=10)
        snap(12, frames_between=2)

        mp4_out = os.path.join(DOCS_DIR, "showroom-demo.mp4")
        gif_out = os.path.join(DOCS_DIR, "showroom-demo.gif")
        palette_png = os.path.join(frames_dir, "palette.png")

        # 18 input frames/sec mapped cleanly to 24fps H.264 MP4
        subprocess.run(
            [
                "ffmpeg", "-y", "-loglevel", "error",
                "-framerate", "16",
                "-i", os.path.join(frames_dir, "frame_%04d.png"),
                "-vf", "scale=1280:800:flags=lanczos,fps=24",
                "-c:v", "libx264", "-preset", "slow", "-crf", "22",
                "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                mp4_out,
            ],
            check=True,
        )

        # Two-pass crisp palette GIF for inline README playback
        subprocess.run(
            [
                "ffmpeg", "-y", "-loglevel", "error",
                "-framerate", "16",
                "-i", os.path.join(frames_dir, "frame_%04d.png"),
                "-vf", "fps=10,scale=960:600:flags=lanczos,palettegen=stats_mode=diff",
                palette_png,
            ],
            check=True,
        )
        subprocess.run(
            [
                "ffmpeg", "-y", "-loglevel", "error",
                "-framerate", "16",
                "-i", os.path.join(frames_dir, "frame_%04d.png"),
                "-i", palette_png,
                "-lavfi", "fps=10,scale=960:600:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle",
                gif_out,
            ],
            check=True,
        )

        # Keep GIF lightweight (< 3.5 MB) if needed
        if os.path.getsize(gif_out) > 3_500_000:
            subprocess.run(
                [
                    "ffmpeg", "-y", "-loglevel", "error",
                    "-framerate", "16",
                    "-i", os.path.join(frames_dir, "frame_%04d.png"),
                    "-vf", "fps=8,scale=800:500:flags=lanczos,palettegen=stats_mode=diff",
                    palette_png,
                ],
                check=True,
            )
            subprocess.run(
                [
                    "ffmpeg", "-y", "-loglevel", "error",
                    "-framerate", "16",
                    "-i", os.path.join(frames_dir, "frame_%04d.png"),
                    "-i", palette_png,
                    "-lavfi", "fps=8,scale=800:500:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle",
                    gif_out,
                ],
                check=True,
            )

        print(f"captured {idx} frames -> {mp4_out}, {gif_out}")
    finally:
        stop_showroom(proc, ctl)
        shutil.rmtree(frames_dir, ignore_errors=True)


def main():
    os.makedirs(DOCS_DIR, exist_ok=True)
    if not os.path.exists(SHOWROOM_BIN):
        raise SystemExit(f"missing {SHOWROOM_BIN}; run ./build.sh first")
    capture_screenshots()
    capture_video()


if __name__ == "__main__":
    main()
