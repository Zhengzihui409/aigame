"""Touch regression for an already installed V0.2 debug APK on the project AVD.

Run with python tools/test_emulator.py from the repository root. This starts the
installed app in a fresh process. No APK is installed, no app data is cleared.
"""
from pathlib import Path
import ast
import re
import struct
import subprocess
import time

TARGET = "emulator-5580"
PACKAGE = "org.aigame.nightwatch"
OUT = Path("build/avd-v0.2")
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
    until("NIGHTWATCH ready version=0.2.0")
    time.sleep(4)
    shot("menu")


def swipe(x, y, end_x, end_y):
    adb("shell", "input", "swipe", x, y, end_x, end_y, 360)


def action(pattern, callback):
    """Wait for a new message only, even on subsequent pause/restart cycles."""
    regex = re.compile("NIGHTWATCH " + pattern)
    count = len(list(regex.finditer(logs())))
    callback()
    deadline = time.monotonic() + 8
    while time.monotonic() < deadline:
        text = logs()
        matches = list(regex.finditer(text))
        if len(matches) > count:
            return matches[-1]
        time.sleep(.15)
    raise TimeoutError(f"{pattern} missing\n{text[-900:]}")


def pause():
    state = action(r"input=pause tick=(\d+) .*?paused=true .*?mana=(\d+) hand=(\[.*?\])",
                   lambda: tap(1436, 54))
    return int(state[1]), int(state[2]), ast.literal_eval(state[3])


def resume(tick):
    action(rf"input=pause tick={tick} .*?paused=false", lambda: tap(931, 322))


def card_x(hand, card):
    return 800 + 140 * hand.index(card) - 70 * (len(hand) - 1)


def play(hand, card, lane, deploy, tick, drag=True):
    x = card_x(hand, card)
    tx, ty = (430 if lane == 0 else 1170), (190 if deploy else 290)
    if not drag:
        action(rf"select={card} tick={tick} ", lambda: tap(x, 638))
    event = action(rf"play={card} side={lane} deploy={str(deploy).lower()} ok=(true|false) "
                   rf"tick={tick} mana=(\d+) hand=(\d+) .*?paused=true",
                   (lambda: swipe(x, 638, tx, ty)) if drag else (lambda: tap(tx, ty)))
    assert int(event[3]) == len(hand) - (event[1] == "true"), event[0]
    print(event[0], flush=True)
    return event[1] == "true", int(event[2])


def win():
    # Pause before targeting each card. Re-read IDs after every draw and shuffle.
    tick, mana, hand = pause()
    for target_tick, card, lane, deploy in [
        (0, 0, 0, True), (70, 1, 1, True), (186, 5, 0, True), (306, 7, 1, True),
        (435, 2, 0, True), (555, 4, 1, True), (655, 3, 1, False), (715, 6, 0, False),
        (905, 9, 1, False), (955, 11, 0, False), (1020, 8, 0, False), (1070, 10, 1, False),
    ]:
        while tick < target_tick:
            resume(tick)
            time.sleep(max(0, (target_tick - tick) / 20 - .22))
            tick, mana, hand = pause()
        ok, left = play(hand, card, lane, deploy, tick, drag=card % 2 == 0)
        if deploy:
            assert ok, f"Could not deploy {card} at tick {tick}"
        assert left == mana - ((2 if deploy else 1) if ok else 0), "Wrong mana"
        if card in (7, 4, 11):
            resume(tick)
            time.sleep(.8)
            shot(f"attack_{card}")
            tick, mana, hand = pause()
    resume(tick)
    tap(1348, 54)
    until("result=WON", 45)
    time.sleep(.5)
    shot("victory")


def run():
    launch()
    action("input=start ", lambda: tap(800, 612))
    opened = action(r"select=0 tick=(\d+) mana=3 hand=5 paused=false", lambda: tap(520, 638))
    time.sleep(.5)
    frozen = shot("held")
    time.sleep(1.5)
    assert frozen == shot("held_later"), "Held screen changed"
    action(rf"select=-1 tick={opened[1]} mana=3 hand=5 paused=false", lambda: tap(800, 400))

    tick, mana, hand = pause()
    assert hand[:5] == [0, 1, 2, 3, 4]
    action(rf"select=-1 tick={tick} mana={mana} hand={len(hand)} paused=true",
           lambda: swipe(card_x(hand, 0), 638, 800, 400))
    assert play(hand, 0, 0, True, tick) == (True, mana - 2)
    hand.remove(0)
    assert play(hand, 1, 0, False, tick, drag=False) == (True, mana - 3)
    time.sleep(1.7)
    frozen = shot("pause")
    time.sleep(1.5)
    assert frozen == shot("pause_later"), "Paused screen changed"
    resume(tick)
    time.sleep(2)
    shot("combat")
    pause()
    action("input=restart ", lambda: tap(670, 321))
    action("input=speed .*?speed=2", lambda: tap(1348, 54))
    until("result=LOST", 90)
    time.sleep(.5)
    shot("defeat")
    action("input=restart ", lambda: tap(800, 476))
    win()
    action("input=restart ", lambda: tap(800, 476))
    pause()
    time.sleep(.6)
    text = logs()
    initial = re.findall(r"start seed=1214 initial=(\d+)", text)
    assert len(initial) == 4 and len(set(initial)) == 1, initial
    assert "paused=true" in text.split("result=WON")[-1], "Victory restart failed"
    shot("restart")
    print("PASS", [line for line in text.splitlines() if "result=" in line], flush=True)


if __name__ == "__main__":
    run()
