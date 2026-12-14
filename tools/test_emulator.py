"""Touch regression for an already installed V0.1 debug APK on the project AVD.

Run with python tools/test_emulator.py from the repository root. This starts the
installed app in a fresh process. No APK is installed, no app data is cleared.
"""
from pathlib import Path
import re
import struct
import subprocess
import time

TARGET = "emulator-5580"
PACKAGE = "org.aigame.nightwatch"
OUT = Path("build/avd")
ROOT = Path(next(line.split("=", 1)[1] for line in Path(".env.local").read_text().splitlines()
                 if line.startswith("AIGAME_TOOLS_ROOT=")))
ADB = ROOT / "android-sdk" / "platform-tools" / "adb.exe"


def adb(*args):
    return subprocess.check_output([str(ADB), "-s", TARGET, *map(str, args)], timeout=45)


def logs():
    pid = adb("shell", "pidof", PACKAGE).decode().strip()
    assert pid.isdigit(), "Game process missing"
    log = adb("logcat", "-d", "--pid=" + pid, "-s", "godot:I", "AndroidRuntime:E")
    text = log.decode(errors="replace").replace("\r", "")
    (OUT / "game.log").write_text(text, encoding="utf-8")
    if "ERROR:" in text or "FATAL EXCEPTION" in text:
        raise RuntimeError(text[-1200:])
    return text


def until(needle, seconds=30):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        text = logs()
        if needle in text:
            return text
        time.sleep(.7)
    raise TimeoutError(f"{needle} missing\n{text[-700:]}")


def shot(name):
    image = adb("exec-out", "screencap", "-p")
    assert struct.unpack(">II", image[16:24]) == (1600, 720), "Unexpected AVD size"
    (OUT / (name + ".png")).write_bytes(image)
    print("captured", name, flush=True)
    return image


def tap(x, y):
    adb("shell", "input", "tap", x, y)


def launch():
    target_name = adb("emu", "avd", "name").splitlines()[0].strip()
    if target_name != b"Aigame_API36" or adb("shell", "getprop", "ro.kernel.qemu").strip() != b"1":
        raise RuntimeError("Wrong emulator")
    OUT.mkdir(parents=True, exist_ok=True)
    adb("shell", "am", "start", "-S", "-W", "-n", PACKAGE + "/com.godot.game.GodotAppLauncher")
    until("NIGHTWATCH ready")
    time.sleep(4)
    shot("menu")


def run():
    launch()
    tap(800, 612)
    until("input=start")
    tap(361, 612)
    tap(1239, 612)
    time.sleep(2)
    tap(1436, 54)
    until("input=pause")
    time.sleep(1)
    frozen = shot("pause")
    time.sleep(1.5)
    assert frozen == shot("pause_later"), "Paused screen changed"
    tap(931, 322)
    time.sleep(2)
    shot("combat")
    tap(1436, 54)
    time.sleep(1)
    tap(670, 321)
    until("input=restart")
    tap(1348, 54)
    until("result=LOST", 90)
    time.sleep(1)
    shot("defeat")
    tap(800, 476)
    time.sleep(.8)
    tap(361, 612)
    tap(1239, 612)
    time.sleep(2.5)
    tap(1348, 54)
    start = time.monotonic()
    cycle = 0
    while time.monotonic() - start < 210:
        text = logs()
        if "result=WON" in text:
            break
        if text.count("result=LOST") > 1:
            raise RuntimeError("Defence failed")
        if cycle % 2 == 0:
            tap(800, 612)
        for x in ([361, 1239] if cycle % 2 else [1239, 361]):
            tap(x, 612)
        if cycle in (1, 4, 8, 13):
            shot(f"attack_{cycle}")
        time.sleep(1.2)
        cycle += 1
    text = until("result=WON")
    time.sleep(1)
    shot("victory")
    tap(800, 476)
    time.sleep(1.2)
    tap(1436, 54)
    time.sleep(1)
    text = logs()
    initial = re.findall(r"start seed=1214 initial=(\d+)", text)
    assert len(initial) == 4 and len(set(initial)) == 1, initial
    assert "paused=true" in text.split("result=WON")[-1], "Victory restart failed"
    shot("restart")
    print("PASS", [line for line in text.splitlines() if "result=" in line], flush=True)


if __name__ == "__main__":
    run()
