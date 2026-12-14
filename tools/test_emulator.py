"""Exercise both fusion directions and force-stop recovery on Aigame_API36."""
from avd_watch import Device


def run(mobile):
    d = Device("0.3.0", "mobile" if mobile else "web")
    if d.start():
        # This AVD is reserved for tests. Replace only our previous test run.
        d.tap(-170, 610)
        d.click("prep seed=", -170, 610)
    else:
        d.click("prep seed=", 0, 610)
    d.shot("workshop")
    if mobile:
        d.tap(-309, 210)
        d.shot("reversed")
    else:
        d.tap(-319, 339)
        d.swipe(324, 493, -486, 493)
        d.shot("drag")
    base, donor = (12, 0) if mobile else (0, 12)
    d.click(f"fused base={base} donor={donor} result=14", 430, 336)
    d.shot("product")
    d.click("start seed=", 480, 50)
    state = d.pause()
    assert state[2][0] == 14
    ok, left = d.play(state, 14, 0, True)
    assert ok and left == state[1] - 2
    if not mobile:
        tick = state[0]
        assert d.start(), "Missing cold resume"
        d.shot("continue")
        d.click(rf"restored phase=\d+ tick={tick} .*?mana={left} hand=\[1, 2, 3, 4\]", 158, 610)
        d.shot("restored")
    d.resume(state[0])
    d.match("garrison id=14 role=spider lane=0 ability=tower" if mobile
            else "built id=14 lane=0 ability=spider")
    d.shot("field", 1 if mobile else 2.6)
    state = d.pause()
    for target, card, lane, deploy in [
        (70, 1, 1, True), (186, 5, 0, True), (330, 7, 1, True),
        (435, 2, 0, True), (555, 4, 1, True), (655, 3, 1, False),
        (715, 6, 0, False), (905, 9, 1, False), (955, 11, 0, False),
        (1020, 8, 0, False), (1070, 10, 1, False),
    ]:
        state = d.wait_until_tick(state, target)
        assert card in state[2], (target, state, card)
        if mobile and card == 2:
            continue
        ok, left = d.play(state, card, lane, deploy, drag=card % 2 == 0,
                          expect=True if deploy else None)
        assert left == state[1] - ((2 if deploy else 1) if ok else 0)
        if card == 7:
            d.resume(state[0])
            d.shot("ramparts", 1)
            state = d.pause()
    d.resume(state[0])
    d.tap(548, 54)
    result = d.match(r"result=WON tick=\d+ fire=\d+ kills=\d+ breaches=\d+", timeout=45)
    d.shot("victory")
    print("PASS", d.out.name, result[0], flush=True)
    if mobile:
        d.click("prep seed=1214 cards=14", 0, 475)
        d.click("start seed=", 480, 50)
        d.tap(548, 54)
        d.match("result=LOST", timeout=60)
        d.shot("defeat")


if __name__ == "__main__":
    run(False)
    run(True)
