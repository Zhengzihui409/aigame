"""Select both ends of an eight-card hand through the real Android screen."""
from avd_watch import Device, PACKAGE, adb
import argparse
import time


def check(width):
    d = Device("0.5.0", f"edge-{width}", width)
    original = adb("shell", "wm", "size").decode()
    if "Override size" in original or "720x1600" not in original:
        raise RuntimeError("Start with the original portrait 720x1600 AVD size")
    try:
        if width == 1280:
            adb("shell", "wm", "size", "720x1280")
            time.sleep(2)
        saved = d.start()
        menu_x = -width * .265
        d.tap(menu_x, 537 if saved else 479)
        d.click("input=about ", 120, 141)
        d.shot("about")
        for name in ("settings", "home"):
            d.match("input=back ", lambda: adb("shell", "input", "keyevent", "BACK"))
            d.shot(name)
        d.click("input=prepare ", menu_x, 393 if saved else 319)
        d.click("input=seeds ", 240, 458)
        for name in ("collapsed", "back-home"):
            d.match("input=back ", lambda: adb("shell", "input", "keyevent", "BACK"))
            d.shot(name)
        d.depart("prep seed=1214 ", saved)
        d.click("forecast night=1 ", 480, 50)
        d.tap(0, 360)
        d.tap(43-width/2, 627)
        d.shot("auto-pause")
        adb("shell", "input", "keyevent", "BACK")
        state = d.pause()
        tick, mana, hand = d.wait_until_tick(state, 246)
        assert len(hand) == 8
        adb("shell", "input", "keyevent", "HOME")
        time.sleep(2)
        adb("shell", "am", "start", "-W", "-n", PACKAGE + "/com.godot.game.GodotAppLauncher")
        assert adb("shell", "pidof", PACKAGE).decode().strip() == d.pid
        d.shot("returned", 1)
        for index, name in [(0, "west"), (7, "east")]:
            d.tap((width / 2 - 43) * (-1 if index == 0 else 1), 627)
            d.shot(name + "-pile")
            if index == 0:
                adb("shell", "input", "keyevent", "BACK")
            else:
                d.tap(0, 660)
            d.shot(name + "-paused")
            x = d.card_x(hand, hand[index])
            same = rf"tick={tick} mana={mana} hand=8 paused=true"
            d.click(f"select={hand[index]} " + same, x, 708)
            d.shot(name)
            d.click("select=-1 " + same, x, 529)
            d.match("select=-1 " + same, lambda: d.swipe(x, 630, 0, 431))
        d.click(r"input=restart .*paused=true", -131, 322)
        d.click("prep seed=1214 ", -131, 322)
        d.click("forecast night=1 ", 480, 50)
        d.tap(0, 360)
        state = d.pause()
        ok, left = d.play(state, 0, 0, True)
        assert ok and left == 1
        d.shot("one-mana")
        ok, left = d.play((state[0], left, state[2][1:]), 1, 1, True, expect=False)
        assert not ok and left == 1
        d.play((state[0], left, state[2][1:]), 2, 1, False)
        d.shot("zero-mana")
        d.resume(state[0])
        d.tap(width / 2 - 251, 54)
        d.match("result=LOST ", timeout=90)
        d.shot("defeat")
        d.click("title continue=false", 181, 595)
        d.tap(menu_x, 407)
        d.shot("codex")
        d.tap(107, 49)
        d.shot("history")
        adb("shell", "input", "keyevent", "BACK")
        d.shot("codex-closed")
        print("CARD_EDGE_AVD PASS", width, tick)
    finally:
        if width == 1280:
            adb("shell", "wm", "size", "reset")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--width", type=int, choices=(1280, 1600), default=1280)
    check(parser.parse_args().width)
