"""Screen-based QA utilities, limited to the project's own Android emulator.

Only real Android input events are used. Debug logs are read to synchronise gestures
with the simulation and check the outcome. Never select a connected phone.
"""
from __future__ import annotations

import ast
import os
from pathlib import Path
import re
import struct
import subprocess
import time

TARGET = "emulator-5580"
PACKAGE = "org.aigame.nightwatch"
BASE = Path(__file__).resolve().parent.parent
ROOT = Path(next(line.split("=", 1)[1] for line in (BASE / ".env.local").read_text().splitlines()
                 if line.startswith("AIGAME_TOOLS_ROOT=")))
ADB = ROOT / "android-sdk" / "platform-tools" / "adb.exe"
QA_ROOT = Path(os.environ.get("AIGAME_QA_ROOT", BASE / "build"))


def adb(*args):
    return subprocess.check_output([str(ADB), "-s", TARGET, *map(str, args)], timeout=55)


def confirm_emulator():
    adb("wait-for-device")
    if (adb("emu", "avd", "name").partition(b"\n")[0].strip() != b"Aigame_API36"
            or adb("shell", "getprop", "ro.kernel.qemu").strip() != b"1"):
        raise RuntimeError("Wrong emulator")


class Device:
    def __init__(self, version, label, width=1600):
        # A Godot export can restart the ADB server. The emulator console can
        # already know the AVD name while the shell is still reconnecting.
        # Wait only for the dedicated serial, within adb()'s existing timeout.
        confirm_emulator()
        installed = adb("shell", "dumpsys", "package", PACKAGE).decode(errors="replace")
        if "versionName=" + version not in installed:
            raise RuntimeError("Install the expected version first")
        self.width = width
        self.version = version
        series = os.environ.get("AIGAME_QA_SERIES", "v" + version[:-2])
        if not re.fullmatch(r"[a-zA-Z0-9._-]+", series):
            raise ValueError("Invalid QA series name")
        self.out = QA_ROOT / ("avd" if series == "final" else "avd-" + series) / label
        self.out.mkdir(parents=True, exist_ok=True)
        self.pid = ""
        self.attempt = 0

    def log(self):
        text = adb("logcat", "-d", "--pid=" + self.pid, "-s", "godot:I", "AndroidRuntime:E")
        text = text.decode(errors="replace").replace("\r", "")
        (self.out / f"game-{self.attempt}.log").write_text(text, encoding="utf-8")
        if "ERROR:" in text or "FATAL EXCEPTION" in text:
            raise RuntimeError(text[-1700:])
        return text

    def match(self, pattern, fn=None, timeout=12):
        regex = re.compile("NIGHTWATCH " + pattern)
        count = 0
        if fn:
            count = len(regex.findall(self.log()))
            fn()
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            text = self.log()
            matches = list(regex.finditer(text))
            if len(matches) > count:
                return matches[-1]
            time.sleep(.2)
        raise TimeoutError(f"No {pattern} after {count} matches\n{text[-1150:]}")

    def start(self):
        self.attempt += 1
        if self.attempt > 1:
            confirm_emulator()
        adb("shell", "am", "start", "-S", "-W", "-n", PACKAGE + "/com.godot.game.GodotAppLauncher")
        self.pid = adb("shell", "pidof", PACKAGE).decode().strip()
        if not self.pid.isdigit():
            raise RuntimeError("App process not found")
        self.match(r"ready version=" + re.escape(self.version), timeout=40)
        # This point skips the logo and is outside every home action even
        # if the first frame finished before the touch reached the device.
        time.sleep(.5)
        self.tap(0, 360)
        time.sleep(4)
        return "title continue=true" in self.log()

    def tap(self, x, y):
        adb("shell", "input", "tap", round(x + self.width / 2), round(y))

    def swipe(self, x, y, xx, yy):
        adb("shell", "input", "swipe", round(x + self.width / 2), round(y),
            round(xx + self.width / 2), round(yy), 405)

    def click(self, pattern, x, y):
        return self.match(pattern, lambda: self.tap(x, y))

    def shot(self, name, delay=.45):
        time.sleep(delay)
        # A daemon restart can return a truncated or empty buffer with exit 0.
        # Only retry the read, never a preceding tap, swipe or card purchase.
        for attempt in range(3):
            if attempt:
                confirm_emulator()
                if adb("shell", "pidof", PACKAGE).decode().strip() != self.pid:
                    raise RuntimeError("Game restarted while capturing " + name)
            try:
                image = adb("exec-out", "screencap", "-p")
            except subprocess.CalledProcessError:
                continue
            if (len(image) >= 45 and image.startswith(b"\x89PNG\r\n\x1a\n")
                    and image[-8:-4] == b"IEND"):
                break
        else:
            raise RuntimeError("No complete AVD screenshot for " + name)
        if struct.unpack(">II", image[16:24]) != (self.width, 720):
            raise RuntimeError("Unexpected AVD size")
        (self.out / (name + ".png")).write_bytes(image)
        print("Captured", name, flush=True)
        return image

    def depart(self, pattern, saved, seed=1214, trial=False):
        self.click("input=prepare ", -self.width * .265, 393 if saved else 319)
        self.shot("departure")
        if trial:
            self.click("input=trial ", 240, 340)
        if seed != 1214:
            self.click("input=seeds ", 240, 458)
            self.click(f"input=seed:{seed} ", {1785:165, 6402:320}[seed], 526)
        if saved:
            self.click("input=start " if trial else "input=journey ", 240, 630)
            self.click(pattern, 137, 417)
        else:
            self.click(pattern, 240, 630)

    def forge_pair(self, pool, base, donor, result, label, swap=False):
        # Match Workshop.layout's single row, short final page and right pager.
        dx = self.width * 335 / 1280
        self.tap(-dx, 455)
        page = 0
        size = (self.width - 80) // 120
        for card in (base, donor):
            target, index = divmod(pool.index(card), size)
            while page != target:
                self.tap(self.width / 2 - 41, 668 if target > page else 580)
                page += 1 if target > page else -1
            count = min(size, len(pool) - page * size)
            pitch = min(142, (self.width - 80) // count)
            center = -40 if len(pool) > size else 0
            self.tap(center + (index + .5 - count / 2) * pitch, 625)
        if swap:
            self.tap(-dx * .54, 289)
            self.shot(label + "-swap")
            self.tap(-dx * .54, 289)
        self.shot(label)
        self.click(f"fused base={base} donor={donor} result={result} ", 0, 455)
        self.shot(label + "-stitch", .1)
        self.tap(0, 230)

    def pause(self):
        state = self.click(r"input=pause tick=(\d+) .*?paused=true .*?mana=(\d+) hand=(\[.*?\])",
                           self.width / 2 - 164, 54)
        return int(state[1]), int(state[2]), ast.literal_eval(state[3])

    def resume(self, tick):
        self.click(rf"input=pause tick={tick} .*?paused=false", 131, 322)

    @staticmethod
    def card_x(hand, card):
        return 140 * hand.index(card) - 70 * (len(hand) - 1)

    def play(self, state, card, lane, deploy, drag=True, expect=True):
        tick, mana, hand = state
        x = self.card_x(hand, card)
        tx, ty = (-370 if lane == 0 else 370), (190 if deploy else 290)
        if not drag:
            self.click(rf"select={card} tick={tick} ", x, 638)
        event = self.match(rf"play={card} side={lane} deploy={str(deploy).lower()} ok=(true|false) "
                           rf"tick={tick} mana=(\d+) hand=(\d+) .*?paused=true",
                           (lambda: self.swipe(x, 638, tx, ty)) if drag else (lambda: self.tap(tx, ty)))
        ok = event[1] == "true"
        if expect is not None and ok != expect:
            raise AssertionError(event[0])
        left = int(event[2])
        if not ok:
            assert mana == left and int(event[3]) == len(hand), event[0]
        else:
            assert int(event[3]) <= len(hand) and left <= mana, event[0]
        return ok, left

    def wait_until_tick(self, state, target):
        while state[0] < target:
            self.resume(state[0])
            time.sleep(max(0, (target - state[0]) / 20 - .22))
            state = self.pause()
        return state
