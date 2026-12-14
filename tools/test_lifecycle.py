"""V0.5 black-box recovery, Android navigation and restart checks on the dedicated AVD."""
import re
import time

from avd_watch import Device, PACKAGE, adb


def run():
    d = Device("0.5.0", "lifecycle")
    fresh = r"prep seed=1785 cards=12 hand=\[0, 1, 2, 3, 4\] night=1 campaign=true"
    d.depart(fresh, d.start(), 1785)
    # On this Android runtime a single key can produce two back notifications.
    # Returning from camp must save and show the title, not also exit the app.
    d.match("title continue=true", lambda: adb("shell", "input", "keyevent", "BACK"))
    d.shot("camp-back")
    d.click("restored phase=4 tick=0 ", -d.width * .265, 299)
    start = r"forecast night=1 raid=-1 side=0 count=27\b"
    d.click(start, 480, 50)
    d.tap(0, 360)
    time.sleep(1.2)
    held = d.click(r"select=0 tick=(\d+) mana=3 hand=5 paused=false", -280, 635)
    tick = int(held[1])
    d.shot("held")
    d.match(rf"select=-1 tick={tick} mana=3 hand=5 ", lambda: adb("shell", "input", "keyevent", "HOME"))
    time.sleep(2.5)
    adb("shell", "am", "start", "-W", "-n", PACKAGE + "/com.godot.game.GodotAppLauncher")
    assert adb("shell", "pidof", PACKAGE).decode().strip() == d.pid
    d.shot("returned", 1.5)

    # Opening the codex and using Android Back must not spend a card or resume.
    frozen = rf"tick={tick} fire=100 paused=true speed=1 mana=3 hand=\[0, 1, 2, 3, 4\]"
    d.click("input=book " + frozen, 120, 443)
    d.match("input=close_book " + frozen, lambda: adb("shell", "input", "keyevent", "BACK"))
    d.shot("back-still-paused")
    d.click(rf"select=0 tick={tick} mana=3 hand=5 paused=true", -280, 635)
    d.match(rf"select=-1 tick={tick} mana=3 hand=5 paused=true",
            lambda: adb("shell", "input", "keyevent", "--longpress", "BACK"))
    d.shot("long-back")
    d.click("input=restart " + frozen, -130, 322)
    d.shot("restart-confirm")
    d.resume(tick)
    now, mana, hand = d.pause()
    assert now >= tick and hand == [0, 1, 2, 3, 4]

    # Saving, opening the new-game picker and backing out preserves the run.
    d.click("title continue=true", -130, 442)
    d.click("input=prepare ", -d.width * .265, 393)
    d.click("input=journey ", 240, 630)
    d.shot("overwrite-confirm")
    d.click("input=cancel_new ", -137, 417)
    d.click("input=return ", -480, 65)
    d.click(rf"restored phase=1 tick={now} fire=100 mana={mana} hand=\[0, 1, 2, 3, 4\]", -d.width * .265, 299)
    d.shot("restored")
    d.click(rf"input=restart tick={now} fire=100 paused=true", -130, 322)
    d.click(fresh, -130, 322)

    # Validate confirmed restart and the loss/retry path against the same seed.
    for i in range(2):
        d.click(start, 480, 50)
        d.tap(0, 360)
        d.match(r"result=LOST tick=\d+ fire=0 ", lambda: d.tap(548, 54), timeout=50)
        if i == 0:
            d.shot("loss")
            d.click(fresh, -137, 595)
    initial = re.findall(r"NIGHTWATCH start seed=1785 initial=(\d+)", d.log())
    losses = re.findall(r"NIGHTWATCH result=LOST tick=(\d+) fire=0 kills=0 breaches=(\d+)", d.log())
    assert len(initial) == 3 and len(set(initial)) == 1, initial
    assert len(losses) == 2 and losses[0] == losses[1], losses
    d.click("title continue=false", 181, 595)
    assert not d.start(), "Defeat restored an old run"
    d.shot("after-failure")
    print("LIFECYCLE_AVD PASS", "held", tick, "restored", now, "losses", losses, flush=True)


if __name__ == "__main__":
    run()
