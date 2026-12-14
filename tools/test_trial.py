"""V0.5 quick trial: skip, change invitation, claim, cold resume and fuse."""
from avd_watch import Device


def run():
    d = Device("0.5.0", "trial")
    if d.start():
        d.tap(-170, 610)
    d.click("prep seed=", -395, 610)
    d.tap(-365, 52)
    d.shot("trial-guide")
    d.tap(480, 50)
    d.click("invitation id=1", 0, 450)
    d.click("invitation id=-1", 0, 320)
    d.shot("skip")
    d.click("forecast night=1 raid=-1 side=0 count=41", 480, 50)
    d.tap(548, 54)
    d.match("result=LOST", timeout=45)
    d.click("prep seed=1214", 0, 475)
    d.click("fused base=0 donor=12 result=14", 430, 336)
    d.tap(480, 50)
    d.click("invitation id=0 side=0", -398, 431)
    d.click("invitation id=2 side=0", 398, 431)
    d.click("invitation id=2 side=1", 480, 320)
    d.shot("scout")
    d.click("forecast night=1 raid=2 side=1 count=44", 480, 50)
    state = d.pause()
    d.click(rf"input=book tick={state[0]} .*?paused=true", 120, 443)
    d.shot("trial-guide-paused")
    d.click(rf"input=close_book tick={state[0]} .*?paused=true", 0, 643)
    for tick, cid, lane, deploy in [
        (0, 14, 0, True), (70, 1, 1, True), (186, 5, 0, True), (330, 7, 1, True),
        (435, 2, 0, True), (555, 4, 1, True), (655, 3, 1, False),
        (715, 6, 0, False), (905, 9, 1, False), (955, 11, 0, False),
        (1020, 8, 0, False), (1070, 10, 1, False)
    ]:
        if tick == 905:
            d.resume(state[0])
            d.shot("wolves", (894 - state[0]) / 20)
            state = d.pause()
        state = d.wait_until_tick(state, tick)
        ok, mana = d.play(state, cid, lane, deploy, drag=cid % 2 == 0,
                          expect=True if deploy else None)
        assert mana == state[1] - ((2 if deploy else 1) if ok else 0)
    d.resume(state[0])
    d.tap(548, 54)
    print(d.match(r"result=WON tick=\d+ fire=\d+ kills=\d+ breaches=\d+", timeout=45)[0])
    d.tap(-363, 365)
    d.tap(0, 365)
    d.shot("loot")
    d.click("claimed action=extract card=15", 0, 550)
    d.shot("receipt")
    assert d.start()
    d.click("restored phase=", 158, 610)
    d.shot("receipt-restored")
    d.click(r"advanced night=2 gold=0 materials=\[15\]", 0, 493)
    d.shot("camp")
    d.tap(-365, 52)
    d.shot("second-guide")
    d.tap(115, 52)
    d.shot("gates")
    d.tap(-205, 52)
    d.tap(324, 487)    # Extracted wolf tooth after five starting cards.
    d.tap(-486, 601)   # East tower, still in its original slot.
    d.shot("upgrade")
    d.click("fused base=1 donor=15 result=16", 430, 336)
    d.tap(480, 50)
    d.click("forecast night=2 raid=-1 side=0 count=41", 480, 50)
    d.shot("rematch", 4)
    state = d.pause()
    # Keep the upgraded building and the other night-one garrisons. Try the
    # leftmost tactical card on each front, using the opposite gate if empty.
    for i, tick in enumerate(range(140, 1100, 120)):
        state = d.wait_until_tick(state, tick)
        if state[1] and state[2]:
            for lane in (i % 2, 1 - i % 2):
                ok, _ = d.play(state, state[2][0], lane, False, expect=None)
                if ok:
                    break
    d.resume(state[0])
    d.tap(548, 54)
    d.match("rewards night=2 ", timeout=45)
    d.shot("rematch-cleared")
    d.click("title continue=false", 0, 500)
    print("INVITE_AVD PASS", flush=True)


if __name__ == "__main__":
    run()
