"""Select both ends of an eight-card hand through the real Android screen."""
from avd_watch import Device, adb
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
        if d.start():
            d.tap(-170, 610)
        d.click("prep seed=1214 ", 0, 610)
        d.click("forecast night=1 ", 480, 50)
        state = d.pause()
        tick, mana, hand = d.wait_until_tick(state, 246)
        assert len(hand) == 8
        for index, name in [(0, "west"), (7, "east")]:
            x = d.card_x(hand, hand[index])
            same = rf"tick={tick} mana={mana} hand=8 paused=true"
            d.click(f"select={hand[index]} " + same, x, 708)
            d.shot(name)
            d.click("select=-1 " + same, x, 529)
            d.match("select=-1 " + same, lambda: d.swipe(x, 630, 0, 431))
        d.click(r"input=restart .*paused=true", -131, 322)
        d.click("prep seed=1214 ", -131, 322)
        d.click("forecast night=1 ", 480, 50)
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
        d.click("title continue=false", 0, 575)
        print("CARD_EDGE_AVD PASS", width, tick)
    finally:
        if width == 1280:
            adb("shell", "wm", "size", "reset")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--width", type=int, choices=(1280, 1600), default=1280)
    check(parser.parse_args().width)
