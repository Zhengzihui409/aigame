"""Black-box Android input replay for the five-night campaign.

Generate the two intended paths once via res://tests/balance_campaign.gd.
No dev-only controls, injected battle state, or input on physical devices.
"""
import argparse
import ast
import json
import re
import time

from avd_watch import Device, BASE, adb


class Expedition:
    def __init__(self, invite, width, restart, seed=1214):
        self.invite = invite
        self.seed = seed
        suffix = f"-{seed}" if seed != 1214 else ""
        self.device = Device("0.5.0", ("raid" if invite else "quiet") + "-" + str(width) + suffix, width)
        self.restart = restart
        self.records = []
        self.verified_cast = False
        with (BASE / "build" / f"five-nights-{seed}.jsonl").open(encoding="utf-8") as fp:
            self.path = [r for r in map(json.loads, fp) if r["raid"] == invite]
        assert [p["night"] for p in self.path] == [1, 2, 3, 4, 5]

    def slot_lists(self):
        # Read only the current visual order. The replay chooses the displayed card.
        matches = re.findall(r" pool=(\[.*?\]) stationed=(\[.*?\]) damaged=(\[.*?\])",
                             self.device.log())
        assert matches, "Missing preparation data"
        return [ast.literal_eval(s) for s in matches[-1]]

    def prepare(self, plan):
        d = self.device
        n = plan["night"]
        print(f"Preparing night {n}", flush=True)
        if n == 1:
            d.shot("01-teaching")
        if n == 2 or n == 4:
            d.tap(-205, 52)
            d.shot(f"0{n}-camp")
        assert not plan["repair"], "This trace expects no automatic repair"
        for base, donor, new_id in plan["fuse"]:
            pool, _, _ = self.slot_lists()
            d.tap(-319, 338)
            page = 0
            for item in (base, donor):
                index = pool.index(item)
                target_page = index // 14
                while page != target_page:
                    d.tap(597 if target_page > page else -597, 544)
                    page += 1 if target_page > page else -1
                d.tap(-486 + (index % 7) * 162, 493 + (index % 14 // 7) * 115)
            d.shot(f"0{n}-preview-{new_id}")
            d.click(f"fused base={base} donor={donor} result={new_id} ", 430, 336)
        if plan["recall"]:
            _, crew, _ = self.slot_lists()
            d.tap(115, 52)
            d.shot(f"0{n}-gates")
            for cid in plan["recall"]:
                i = crew.index(cid)
                d.click(f"service=recall:{cid} ok=true", -137 + (i % 2) * 582, 247 + (i // 2) * 126)
                crew.remove(cid)
        d.tap(-45, 52)
        if n in (3, 4):
            oid, side = plan["offer"]
            d.click("invitation id=1", 0, 465)
            if oid < 0:
                d.click("invitation id=-1", 0, 320)
            else:
                d.click(f"invitation id={oid}", (oid - 1) * 398, 465)
                d.click(f"invitation id={oid} side={side}", 246 + 236 * side, 320)
        d.shot(f"0{n}-scout")
        raid, side = plan["offer"]
        number = [27, 36, 49, 60, 70][n-1] + (3 if raid == 0 else 0)
        d.click(rf"forecast night={n} raid={raid} side={side} count={number}\b", 480, 53)

    def _restore(self, pattern):
        d = self.device
        assert d.start(), "Saved game missing"
        d.shot("continue-" + str(d.attempt))
        d.click("restored " + pattern, 158, 610)

    def combat(self, plan, paused=None):
        d = self.device
        n = plan["night"]
        state = d.pause() if paused is None else paused
        orders = []
        if state[2] != plan["hand"]:
            # Varying touch times can kill a sentry that survived in the
            # reference run. A fallen sentry returns as a real card next night.
            _, crew, _ = self.slot_lists()
            fallen = [cid for cid in (2, 4) if str(cid) in plan["stationed"] and cid not in crew]
            if not fallen or not any(cid in state[2] for cid in fallen):
                raise AssertionError((n, "unexpected starting hand", state))
            d.shot(f"0{n}-garrison-gap")
            for cid in fallen:
                if cid in state[2] and state[1] >= 2:
                    ok, left = d.play(state, cid, plan["stationed"][str(cid)], True)
                    orders.append([state[0], cid, ok, left])
                    state = state[0], left, [card for card in state[2] if card != cid]
                    print("Redeployed fallen guard", cid, "night", n, flush=True)
        if n == 1:
            held = d.click(r"select=0 tick=(\d+) mana=3 hand=5 paused=true", -280, 635)
            d.shot("01-hand")
            d.click(rf"select=-1 tick={held[1]} mana=3 hand=5 paused=true", 0, 415)
        if n == 5:
            d.tap(120, 443)
            d.shot("05-relics")
            d.tap(0, 643)
        if self.seed == 6402 and n == 3:
            # Check the raven without removing either garrison.
            assert self.path[1]["pick_card"] == "raven" and state[2][0] == 15
            ok, left = d.play(state, 15, 0, False)
            orders.append([state[0], 15, ok, left])
            d.resume(state[0])
            d.shot("03-raven", 1.8)
            state = d.pause()
        captured = False
        for order in plan["actions"]:
            tick = order["tick"]
            cid = order["id"]
            if n == 5 and not captured and tick >= 1440:
                d.resume(state[0])
                d.shot("05-cast", max(.2, (1426-state[0]) / 20))
                state = d.pause()
                captured = True
                if self.restart and not self.invite:
                    # This is a separate process. The pause, living king, charge
                    # timer and previous four nightly reports must all survive.
                    prior = d.log().split("NIGHTWATCH forecast night=5")[-1]
                    assert "boss=boss_warn" in prior
                    self._restore(rf"phase=1 tick={state[0]} .*?mana={state[1]} ")
                    d.shot("05-king-resumed")
                    self.verified_cast = True
            if n == 1 and tick == 180:
                d.resume(state[0])
                d.shot("01-field", 1.2)
                state = d.pause()
            if tick >= plan["tick"] - 12:
                continue
            state = d.wait_until_tick(state, tick)
            if cid not in state[2]:
                assert not order["deploy"] or n == 5, ("placement missing", n, state, order)
                continue
            placement = order["deploy"]
            ok, left = d.play(state, cid, order["side"], placement, drag=(cid % 2 == 0),
                              expect=True if placement and n < 5 else None)
            if not ok and placement and n == 5 and left > 0:
                # The old guard may still be alive at this tick. Use the reinforcement side.
                ok, left = d.play(state, cid, order["side"], False, expect=None)
            orders.append([state[0], cid, ok, left])
            if self.restart and self.invite and n == 4 and len(orders) == 1:
                self._restore(rf"phase=1 tick={state[0]} .*?mana={left} ")
                d.shot("04-queue-resumed")
        d.resume(state[0])
        # Wait for the reward page of this night, never an earlier victory.
        d.match(f"rewards night={n} ", timeout=95)
        segment = d.log().split("NIGHTWATCH forecast night=" + str(n))[-1]
        if self.verified_cast and n == 5:
            segment = prior + segment
        results = re.findall(r"result=WON tick=(\d+) fire=(\d+) kills=(\d+) breaches=(\d+)", segment)
        assert results, (n, segment[-550:])
        ticks, hp, kills, leaks = map(int, results[-1])
        expected = [27, 36, 49, 60, 70][n-1] + (3 if plan["offer"][0] == 0 else 0)
        assert hp > 0 and ticks > 1000 and kills + leaks == expected
        stats = dict(night=n, ticks=ticks, hp=hp, kills=kills, leaks=leaks, orders=orders,
                     interrupts=segment.count("boss=boss_interrupt"))
        print("Cleared", n, hp, kills, "accepted", sum(a[2] for a in orders),
              "interrupts", stats["interrupts"], flush=True)
        if n == 5:
            for tag in ("boss_warn", "boss_rage", "boss_down", "boss_interrupt"):
                assert "boss=" + tag in segment, (n, tag)
        self.records.append(stats)
        d.shot(f"0{n}-outcome")

    def collect(self, plan):
        d = self.device
        n = plan["night"]
        if plan["claim"]:
            key = plan["claim"]
            i = ["revive", "extract", "sell"].index(key)
            d.tap((i-1)*363, 360)
            d.click("claimed action=" + key, 0, 550)
        for group, pick, names in (("draft", "pick_card", "cards"), ("relic", "pick_relic", "relics")):
            key = plan[pick]
            i = plan[names].index(key)
            d.tap((i-1)*393, 385)
            if n == 1 or n == 3 or group == "draft" and n == 4:
                d.shot(f"0{n}-{group}")
            d.click(f"picked {group}:{key} night={n}", 0, 590)
            if self.restart and self.invite and n == 2 and group == "draft":
                self._restore("phase=2 ")
                d.shot("02-reward-resumed")
        d.shot(f"0{n}-report")
        d.click(f"advanced night={n+1} ", 0, 575)

    def run(self):
        d = self.device
        started = time.monotonic()
        original = adb("shell", "wm", "size").decode()
        override = re.search(r"Override size: (\d+x\d+)", original)
        changed = d.width != 1600
        try:
            if changed:
                adb("shell", "wm", "size", f"720x{d.width}")
                time.sleep(2)
            if d.start():
                d.tap(-170, 610)
            if self.seed == 6402:
                for _ in range(2):
                    d.click("input=seed ", 395, 608)
            d.shot("00-home")
            d.click(f"prep seed={self.seed} cards=12", 0, 608)
            for plan in self.path:
                self.prepare(plan)
                self.combat(plan)
                if plan["night"] < 5:
                    self.collect(plan)
            d.click("title continue=false", 0, 610)
            d.shot("home-after-win")
            report = {"wall_seconds":round(time.monotonic()-started, 1), "nights":self.records}
            (d.out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
            print("FIVE_NIGHTS_AVD PASS", report["wall_seconds"], flush=True)
        finally:
            if changed:
                adb("shell", "wm", "size", override[1] if override else "reset")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--route", choices=("raid", "quiet"), default="raid")
    parser.add_argument("--width", choices=(1280,1600), type=int, default=1600)
    parser.add_argument("--seed", choices=(1214,6402), type=int, default=1214)
    parser.add_argument("--restart", action="store_true", help="Cold restore after draft and during queued orders (raid) or during the final boss encounter (quiet).")
    options = parser.parse_args()
    Expedition(options.route == "raid", options.width, options.restart, options.seed).run()
