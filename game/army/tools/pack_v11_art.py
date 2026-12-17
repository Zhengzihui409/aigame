"""Rebuild the V0.11 plates from the approved local studies, never the simulation.

Python 3.13, Pillow 12.1.1, numpy 2.5.5. Optional --source points at the
read-only build directory. All output belongs to the checkout of this script.
Run Godot --headless --path game --import afterwards.
"""
import argparse
from collections import defaultdict
from pathlib import Path
import re
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageOps

ARMY = Path(__file__).resolve().parents[1]
OUT = ARMY / "art/v11"
# A workspace-local pip --target can be used on hosts with a shared Python.
sys.path.append(str(ARMY.parents[1] / "build/verify-v11-pack/python"))
import numpy as np

LANCZOS = Image.Resampling.LANCZOS
GRIDS = {
    "units_ally": "skeleton spider archer wolf bat iron_guard brute necromancer wraith",
    "units_foe": "bone_guard armored wolf archer enemy_spider enemy_brute enemy_mage enemy_wraith bone_thrall",
    "units_boss": "boss_alpha_wolf boss_broodmother boss_iron_colossus boss_crypt_lich boss_monarch boss_monarch_rage pup hatchling shade",
    "buildings_wc": "hall workshop barrack mine altar morgue furnace empty gate",
    "camps_residents_wc": "barrack keep residents bastion",
    "structures_wc": "gatehouse_intact camp_ruin_wood keep_ruin_stone gatehouse_breached",
    "organs_wc": "bone_marrow web_silk wolf_fang bat_wing iron_plate keen_eye giant_heart venom_sac leech_fang thorn_shell soul_siphon frost_touch volatile_core gold soul blueprint",
    "relics_wc": "empty_coffin_drum stitch_needle soul_bell lantern_path blank_deed vigil_candle shield map hourglass",
    "wings_wc": "bat_wing web_silk",
}


def connected(mask, minimum=0):
    """Four-connected scanline flood. Keep border runs, or islands >= minimum."""
    h, w = mask.shape
    edges = np.diff(np.pad(mask, ((0, 0), (1, 1))), axis=1)
    ys, xs = np.nonzero(edges)
    runs = defaultdict(list)
    parent = [0]

    def root(i):
        while i != parent[i]:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for y, (lo, hi) in zip(ys[::2].tolist(), xs.reshape(-1, 2).tolist()):
        node = len(parent)
        parent.append(0 if not minimum and (not y or not lo or hi == w or y == h-1) else node)
        for l, r, j in runs[y-1]:
            if r <= lo:
                continue
            if l >= hi:
                break
            p, q = root(j), root(node)
            parent[max(p, q)] = min(p, q)
        runs[y].append((lo, hi, node))

    area = defaultdict(int)
    if minimum:
        for line in runs.values():
            for l, r, j in line:
                area[root(j)] += r-l
    out = np.zeros_like(mask)
    for y, line in runs.items():
        for l, r, j in line:
            i = root(j)
            if (area[i] >= minimum if minimum else not i):
                out[y, l:r] = True
    return out


def dilate(mask, size=3):
    return np.asarray(Image.fromarray(mask.astype('uint8')).filter(ImageFilter.MaxFilter(size))) != 0


# Explicit passages through strings, chain loops and gaps between limbs. The
# two archer paintings have different proportions. Coordinates are in-cell.
PASSAGES = {
    "archer": [(269, 139), (267, 225), (264, 179), (199, 158), (152, 159), (233, 177), (90, 359)],
    "wing": [(186, 112)],
    "red_archer": [(276, 280), (281, 412), (330, 486)],
    "brute": [(125, 207), (165, 301)], "necromancer": [(310, 226)],
    "bone_guard": [(444, 380), (332, 394), (371, 392)],
    "armored": [(452, 361), (306, 375)],
    "enemy_spider": [(299, 331), (269, 353)],
    "enemy_brute": [(452, 315), (204, 373), (338, 389), (435, 460), (563, 580)],
    "enemy_mage": [(207, 274)], "bone_thrall": [(340, 453)],
    "boss_alpha_wolf": [(275, 542)], "boss_iron_colossus": [(445, 341)],
    "boss_broodmother": [(270, 340), (224, 344)], "hatchling": [(262, 367)],
    "workshop": [(523, 417), (550, 435)], "furnace": [(299, 214)],
    # Open sky inside the broken timber braces and between the split palings.
    "camp_ruin_wood": [(267, 248), (282, 252), (287, 276), (295, 268),
                       (317, 261), (337, 249), (352, 280), (341, 290), (116, 301)],
    "residents": [(398, 309)], "soul_siphon": [(248, 97)],
    "giant_heart": [(177,161), (312,162), (352,196), (144,196), (122,259),
                    (370,261), (160,324), (335,321), (291,366), (195,366)],
    "stitch_needle": [(484, 173), (454, 210), (500, 276), (416, 313), (239, 421)],
    "lantern_path": [(405, 177), (316, 220), (376, 223), (304, 253)],
    "vigil_candle": [(463, 464)], "hourglass": [(300, 328), (394, 333)],
}


def glow_mask(size, name):
    """Paper carrying colored light. Exclude the opaque ink of its emitter."""
    mask = Image.new("L", size)
    draw = ImageDraw.Draw(mask)
    if name == "boss_alpha_wolf":
        draw.ellipse((0, 0, 405, 425), 1)
        draw.polygon([168,154, 265,202, 316,228, 297,251, 342,282, 383,304,
                      398,333, 216,452, 180,341, 183,257, 150,228, 174,201, 158,190], 0)
    elif name == "boss_monarch_rage":
        draw.ellipse((85, 0, 515, 316), 1)
        draw.polygon([241,175, 261,129, 308,131, 325,181, 378,182, 465,238,
                      467,351, 235,365, 229,247, 256,209], 0)
    elif name == "altar":
        draw.polygon([282,124, 395,118, 421,216, 405,285, 281,285, 265,224], 1)
    elif name == "empty":
        draw.polygon([69,190, 240,190, 248,336, 112,386, 75,372], 1)
    elif name == "vigil_candle":
        draw.ellipse((167, 17, 465, 342), 1)
        draw.polygon([269,253, 295,230, 355,217, 379,220, 375,344, 269,356], 0)
    elif name == "keep_ruin_stone":
        # The two wisps are translucent. Stop at the broken wall and rafters.
        draw.polygon([174, 86, 231, 86, 209, 181, 190, 179], 1)
        draw.polygon([358, 71, 448, 71, 448, 182, 374, 205, 355, 194], 1)
    elif name == "soul_siphon":
        draw.ellipse((44, 118, 462, 495), 1)
        draw.polygon([174,204, 321,204, 351,319, 340,366, 312,398, 326,420,
                      298,437, 252,443, 201,438, 169,421, 181,393, 151,356, 143,319], 0)
    elif name in ("boss_crypt_lich", "enemy_mage", "lantern_path"):
        if name == "lantern_path":
            lamps = [(229, 363, 48, 81), (469, 289, 48, 81)]
        elif name == "enemy_mage":
            lamps = [(173, 356, 39, 67)]
        else:
            lamps = [(155, 336, 40, 60)]
        for x, y, w, h in lamps:
            draw.ellipse((x-160, y-160, x+160, y+160), 1)
            draw.polygon([x-w,y-h+22, x,y-h-4, x+w,y-h+22, x+w-6,y+h-8,
                          x,y+h, x-w+6,y+h-8], 0)
        if name != "lantern_path":
            dx = 16 if name == "enemy_mage" else 0
            draw.polygon([118+dx,173, 278,167, 373,473, 252,429, 200+dx,266, 113+dx,244], 0)
    return np.asarray(mask) > 0


def matte(cell, name, png=False):
    rgb = np.array(cell, dtype=np.float32)
    edges = np.concatenate((rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]))
    navy = np.median(edges, axis=0)
    delta = rgb - navy
    distance = np.abs(delta).max(axis=2)
    lo, hi = (6, 17) if png else (8, 17)
    # Never key the interior of a figure. Pass *through* the web filaments
    # on a coarse mask to reach the paper between strands, then resolve their
    # real coverage at source resolution. The other organs keep their ink.
    if name == 'web_silk':
        paper = connected(dilate(distance <= 10, 15))
        alpha = np.where(paper, np.clip((delta.max(2)-7)/107, 0, 1)**.65, 1)
        ink = np.clip(rgb + (1-alpha[..., None])*[96, 112, 128]+28, 0, 255)
        return Image.fromarray(np.dstack((ink, alpha*255)).astype('uint8'))
    else:
        # Small gates into actual negative space inside the bow / between limbs.
        # These temporary bridges affect reachability only, never painted pixels.
        gates = Image.new("L", cell.size)
        pen = ImageDraw.Draw(gates)
        for x, y in PASSAGES.get(name, ()):
            pen.line((x, y, x, 0 if y < cell.height/2 else cell.height-1), 1)
        light = glow_mask(cell.size, name)
        gate = np.asarray(gates) > 0
        # Only the 1-pixel rim around true paper can turn translucent. A
        # similar dark-blue stroke farther inside the figure stays opaque.
        tolerance = lo+3
        if name == 'archer':
            # Bone shadows on the B study were baked into the navy between
            # shaft and forearm, under the jaw and next to the trailing heel.
            shadows = Image.new('L', cell.size)
            margin = ImageDraw.Draw(shadows)
            margin.polygon([206,176, 279,174, 285,183, 248,183, 234,179], 1)
            margin.polygon([70,342, 96,348, 99,357, 80,369], 1)
            margin.polygon([117,151, 155,152, 155,162, 127,162], 1)
            tolerance = np.where(np.asarray(shadows), 18, tolerance)
        if name in GRIDS["structures_wc"].split():
            # Suppress JPEG chroma ringing along the ink, keeping the deep
            # shadows of the arch, windows and rubble behind the contour.
            lo, hi, tolerance = 12, 24, 15
        flood = connected((distance <= tolerance) | gate | light)
        outside = dilate(flood & (distance <= tolerance))
        ramp = np.clip((distance-lo)/(hi-lo), 0, 1)
        if name == "archer":
            ramp = np.where(tolerance > hi, np.clip((distance-15)/10, 0, 1), ramp)
        alpha = np.where(outside, ramp*ramp*(3-2*ramp), 1)
        if light.any():
            intensity = np.clip((delta.max(2)-9)/150, 0, 1)
            # Extend into smooth spill bounding the light, stopping at ink.
            spill = (delta.min(2) > -6) & (distance < 88)
            glow = (light & (delta.min(2) > -6)) | (spill & connected(spill | light) & dilate(light, 17))
            alpha[glow] = intensity[glow]
        # Remove isolated JPEG speckles. Keep the gaps between fingers and
        # the thin outline of the dark subjects; soften the contour only.
        alpha *= connected(alpha > .035, 16 if png else 44)
        soft = np.asarray(Image.fromarray((alpha*255).astype('uint8')).filter(
            ImageFilter.GaussianBlur(.55))) / 255.
        alpha = np.where(dilate(alpha < .99) & (alpha > 0), .40*alpha + .60*soft, alpha)
    # Solve foreground * coverage + navy * (1 - coverage) = scanned color.
    alpha[alpha < .055] = 0
    clean = navy + delta / np.maximum(alpha[..., None], .12)
    return Image.fromarray(np.dstack((clean.clip(0, 255), alpha*255)).round().astype('uint8'))


def bleed(img, depth=6):
    """Propagate straight RGB into transparent texels without changing alpha."""
    pixels = np.array(img)
    rgb = pixels[:, :, :3]
    live = pixels[:, :, 3] > 0
    for _ in range(depth):
        y, x = np.nonzero(dilate(live) & ~live)
        weight = np.zeros((len(x), 1), np.int32)
        total = np.zeros((len(x), 3), np.int32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)):
            valid = live[y+dy, x+dx, None]
            weight += valid
            total += rgb[y+dy, x+dx] * valid
        rgb[y, x] = total // weight
        live[y, x] = True
    return Image.fromarray(pixels)


def tight(img):
    return img.getchannel("A").getbbox()


def trim(img):
    box = tight(img)
    assert box and min(box[0], box[1], img.width-box[2], img.height-box[3]) > 0, box
    return img.crop(box)


def fit_rgba(img, size):
    # Filter premultiplied RGBA. Clamp Lanczos ringing outside the contour.
    im = ImageOps.contain(trim(img), size, LANCZOS)
    a = np.array(im)
    a[a[:, :, 3] < 12] = 0
    return Image.fromarray(a)


def wall_plates(courtyard, valley):
    """One continuous ridge and road under the moving gate and siege sprites.

    The studies include *three* permanent intact gates. Keep the inner curtain
    wall, but clear the doorways and the eastern towers from the backing art
    so they cannot show through a breach. Coordinates are in 1600x900 paint.
    """
    city = np.array(courtyard, dtype=np.float32)
    city *= np.linspace([1., 1., 1.], [.96, .96, 1.04], 1600)
    field = np.array(valley, dtype=np.float32)
    joined = np.hstack([city, field])
    y, x = np.ogrid[:900, -1600:1600]

    def fade(t):
        t = np.clip(t, 0, 1)
        return t*t*(3-2*t)

    def wash(start, end, source, coverage):
        area = joined[:, 1600+start:1600+end]
        area += (source-area)*coverage[..., None]

    # One forward-running strip, with a lower, broader summit behind the
    # wall. Blend into the original mist before the unmodified bridge.
    dx = x[:, 1240:1980]
    ridge = field[:, 462:988]
    ridge = Image.fromarray(ridge.astype('uint8')).resize((740, 946), LANCZOS)
    ridge = np.asarray(ridge, dtype=np.float32)[:900]
    # Do not stamp the central cloud formation a second time over the wall.
    sky = Image.fromarray(field[:56, 703:1009].astype('uint8')).resize((470, 114), LANCZOS)
    cloud = ridge[:114, 239:709]
    cy, cx = np.ogrid[:114, :470]
    opacity = fade(cx/69)*fade((470-cx)/36)*fade((114-cy)/26)
    cloud += (np.asarray(sky)-cloud)*opacity[..., None]
    road = field[:, 220:720]
    paving = np.asarray(Image.fromarray(road.astype('uint8')).resize((740, 900), LANCZOS))
    ridge += (paving-ridge)*fade((y-320)/64)[..., None]
    # Below the threshold, use an uninterrupted stretch of the second lane
    # and moss from the eastern bank. No reversed columns or reflected rocks.
    foreground = field[:, 342:1082]
    ridge += (foreground-ridge)*fade((y-604)/42)[..., None]
    span = 380-124*fade((y-300)/113)-114*fade((y-592)/84)
    coverage = fade((dx+360)/70)*fade((span-dx)/(35+46*fade((y-100)/100)))
    wash(-360, 380, ridge, coverage)

    # Retain the courtyard's original far turret, sharp mortar and banner.
    # Complete just its curtain with a second run of the same rising wall.
    mask = Image.new("L", (1600, 900))
    pen = ImageDraw.Draw(mask)
    pen.polygon([1200,154, 1242,154, 1242,142, 1310,142, 1310,188, 1315,187,
                 1315,559, 1288,560, 1200,530], 255)
    pen.rectangle((1199,235,1251,505), 255)
    city_mask = np.asarray(mask.filter(ImageFilter.GaussianBlur(0.7)))/255.
    wash(-360, -285, city[:, 1240:1315], city_mask[:, 1240:1315])
    wall = Image.fromarray(city[:, 1147:1243].astype('uint8')).resize((178, 1260), LANCZOS)
    wall = np.asarray(wall, dtype=np.float32)[88:988]
    battlements = Image.new("L", (96, 900))
    ImageDraw.Draw(battlements).polygon([0,273, 5,272, 5,284, 14,281, 14,269, 20,267,
        20,278, 29,275, 29,264, 37,262, 37,274, 47,270, 47,258, 54,258, 54,268,
        66,264, 66,252, 74,251, 74,262, 87,258, 87,245, 96,246, 96,494, 0,460], 255)
    mask = battlements.resize((178, 1260), LANCZOS).crop((0,88,178,988))
    wash(-285, -107, wall, np.asarray(mask)/255.)

    # Reconnect the paved yard at the foot of the gate to the lower road.
    wash(-360, -126, city[:, 1240:1474], fade((y-551)/26)*fade((-x[:, 1240:1474]-158)/119))
    # The main keep and both wings must disappear when the camp falls.
    dx = x[:, 2920:]
    east = field[:, 325:605].copy()
    # Carry the far side of the ridge off the eastern frame without
    # importing the moon, flag or another copy of the cloud bank.
    east_sky = Image.fromarray(field[:204, 875:1051].astype('uint8')).resize((280, 204), LANCZOS)
    east[:204] += (np.asarray(east_sky)-east[:204])*fade((204-y[:204])/95)[..., None]
    wash(1320, 1600, east, fade((dx-1320-65*fade((y-246)/100))/58)*fade((549-y)/32))

    # The stone apron survives a siege. Reuse the courtyard's actual paving
    # and low retaining wall, with the creek ending against its rocky foot.
    paving = Image.fromarray(city[541:688, 851:1180].astype('uint8'))
    paving = np.asarray(paving.resize((256, 246), LANCZOS), dtype=np.float32)
    dx = x[:, 2944:]-1344
    dy = y[402:648]-402
    lip = 116-.34*dx
    opacity = fade((dx-30)/48)*fade(dy/52)*fade((lip+58-dy)/21)
    yard = joined[402:648, 2944:]
    yard += (paving*[.76,.79,.91]-yard)*opacity[..., None]
    wall = Image.fromarray(city[404:580, 172:408].astype('uint8'))
    mask = Image.new("L", wall.size)
    ImageDraw.Draw(mask).polygon([2,81, 39,74, 70,65, 92,55, 109,54, 124,45, 142,43,
        171,34, 187,27, 200,21, 224,21, 231,70, 223,95, 228,124, 188,118, 168,122,
        155,142, 126,151, 100,157, 42,169, 7,164], 255)
    stones = np.asarray(wall.resize((277, 163), LANCZOS), dtype=np.float32)[:, :256]
    opacity = np.asarray(mask.resize((277, 163), LANCZOS).filter(ImageFilter.GaussianBlur(1.2)))[:, :256]/255.
    face = joined[449:612, 2944:]
    face += (stones*[.90,.94,1.05]-face)*opacity[..., None]
    panorama = Image.fromarray(joined.clip(0, 255).astype('uint8'))
    return panorama.crop((0, 0, 1600, 900)), panorama.crop((1600, 0, 3200, 900))


def scene_plates(root, bridge, studio, gen):
    hub = root / "home-design-v11"
    expedition = root / "expedition-design-v11"
    plates = {
        "battle_valley": bridge/"valley.png", "citadel_courtyard": gen/"citadel_empty.jpg",
        "forge_room": studio/"forgeRoom.jpg", "hub_16x9": hub/"court-night.jpg",
        "hub_20x9": hub/"court-wide.jpg", "world_map": expedition/"world-night.jpg",
        "fog_map": expedition/"fog.jpg",
    }
    for key in "crossing wolf silk iron tomb king".split():
        for wide in (False, True):
            plates[f'migrate_{key}' + ('_wide' if wide else '')] = expedition/(key+('-wide' if wide else '')+'.jpg')
    for key in "howl queen colossus lich monarch".split():
        plates["boss_"+key] = studio/(key+".jpg")
    for key, src in zip(("warden", "stitcher", "harbinger"), ("warden", "stitch", "vanguard")):
        plates["lord_"+key] = studio/(src+".jpg")
    city, valley = wall_plates(*(ImageOps.fit(Image.open(plates[key]).convert("RGB"),
        (1600, 900), LANCZOS) for key in ("citadel_courtyard", "battle_valley")))
    for key, src in plates.items():
        size = (1800, 772) if key == "hub_20x9" else (1600, 900)
        if key.startswith("migrate_"):
            size = (1600 if key.endswith("_wide") else 1280, 720)
        elif key.startswith(("lord_", "boss_")):
            size = (640, 360)
        im = {"battle_valley": valley, "citadel_courtyard": city}.get(key)
        if im is None:
            im = ImageOps.fit(Image.open(src).convert("RGB"), size, LANCZOS)
        im.save(OUT/(key+".webp"), quality=89, method=6)
    return list(plates)


def grid_plates(root, bridge, studio, gen):
    sources = {
        "units_ally": bridge/"balanced.png", "units_foe": studio/"foes.jpg",
        "units_boss": bridge/"bossgrid.jpg", "buildings_wc": studio/"sites.jpg",
        "camps_residents_wc": gen/"enemy_camps_residents.jpg",
        "structures_wc": root/"v11-refinement-raw"/"nightwatch_architectural_spritesheet_1797474221571.jpg",
        "organs_wc": studio/"organs.jpg", "relics_wc": studio/"relics.jpg",
    }
    round_plate = Image.open(bridge/"round.png").convert("RGB")
    plates = {"C": Image.new("RGBA", round_plate.size)}
    for key, file in sources.items():
        original = Image.open(file).convert('RGB')
        names = GRIDS[key].split()
        n = int(len(names)**.5)
        xs = ys = [round(i*original.width/n) for i in range(n+1)]
        if key == "units_ally":
            ys = [0, 418, 808, 1254]  # brute's skull overlaps the equal grid
        elif key == "camps_residents_wc":
            ys = [0, 531, 1024]
        elif key == "buildings_wc":
            ys = [0, 704, 1324, 2048]
        paper = Image.new("RGBA", original.size)
        if key == "units_ally":
            plates["B"] = paper
        cell = 256 if n == 4 or key == "relics_wc" else 512
        side = cell*n
        dest = Image.new("RGBA", (side, side))
        for i, name in enumerate(names):
            col, row = i % n, i // n
            use_c = key == "units_ally" and name in ("spider", "bat")
            bounds = xs[col], ys[row], xs[col+1], ys[row+1]
            src = (round_plate if use_c else original).crop(bounds)
            label = "red_archer" if key == "units_foe" and name == "archer" else name
            art = matte(src, label, file.suffix == ".png")
            (plates["C"] if use_c else paper).paste(art, bounds)
            limit = cell - (40 if cell == 512 else 24)
            piece = fit_rgba(art, (limit, limit))
            dest.paste(piece, (col*cell+(cell-piece.width)//2, row*cell+(cell-piece.height)//2))
        if key == "units_boss":
            plates["G"] = paper.resize((1800, 1800), LANCZOS).crop((1250, 60, 1750, 560))
        save_grid(dest, key, cell, names)
    wings = Image.open(bridge/"wings.png").convert("RGB")
    plates["W"] = Image.new("RGBA", wings.size)
    box = (0, 0, 418, 418)
    plates["W"].paste(matte(wings.crop(box), "wing", True), box)
    wing = cut_piece(plates['W'], 2, PARTS["wing"][1])[0]
    # Use the larger silk bundle on the wolf's back in the graft study.
    web = Image.open(studio/"web.jpg").convert("RGBA").crop((180,780,530,1040))
    sac = cut_piece(web, 1, [70,142,80,109,98,83,126,65,140,52,164,46,202,42,
                            224,46,257,57,278,72,296,95,302,111,293,143,269,150,
                            231,170,236,191,204,194,168,200,113,196,89,186,72,168])[0]
    dest = Image.new('RGBA', (1024, 1024))
    for i, art in enumerate((wing, sac)):
        piece = fit_rgba(ImageOps.expand(art, 3), (472, 760))
        dest.paste(piece, (i*512+(512-piece.width)//2, (1024-piece.height)//2))
    save_grid(dest, "wings_wc", 512, ["bat_wing", "web_silk"])
    return plates


def save_grid(dest, key, cell, names):
    cols = dest.width // cell
    tile_h = dest.height if key == 'wings_wc' else cell
    rows = []
    for i, name in enumerate(names):
        x, y = i%cols*cell, i//cols*tile_h
        tile = dest.crop((x, y, x+cell, y+tile_h))
        l, t, r, b = tight(tile)
        assert min(l, t, cell-r, tile_h-b) >= 9
        rows.append((name, x+l, y+t, r-l, b-t))
        if name == "residents":
            # Dark vertical channel between the lantern and the cart wheel.
            a = np.asarray(tile.getchannel('A'))
            split = 265 + int(a[:, 265:294].sum(axis=0).argmin())
            assert not a[:, split].any()
            for who, start, end in (("ghost", 0, split), ("cart_skeleton", split, cell)):
                l, t, r, b = tight(tile.crop((start, 0, end, cell)))
                rows.append((who, x+start+l, y+t, r-l, b-t))
    if key == "structures_wc":
        # Unmixing and Lanczos can clip translucent ink to black. Recover its
        # pigment from nearby opaque paint *before* the six-texel RGB bleed.
        pixels = np.array(dest)
        rgb, alpha = pixels[:, :, :3], pixels[:, :, 3]
        clipped = (alpha > 0) & (alpha < 220) & (rgb.max(2) < 18)
        pigment = np.asarray(dest.convert("RGBa").filter(ImageFilter.BoxBlur(1)).convert("RGBA"))
        rgb[clipped] = np.maximum(pigment[:, :, :3][clipped], [8, 9, 12])
        dest = Image.fromarray(pixels)
    dest = bleed(dest)
    dest.save(OUT/(key+".png"), compress_level=7)
    # Godot pixel coordinates, anchor relative to the tight region's top left.
    # Use sole center, not weapon / cape center, for asymmetric standing poses.
    centers = {
        ("units_ally", "archer"): .33, ("units_ally", "skeleton"): .53,
        ("units_ally", "necromancer"): .46, ("units_boss", "boss_alpha_wolf"): .54,
        ("units_boss", "boss_crypt_lich"): .59, ("units_foe", "enemy_mage"): .60,
        ("units_foe", "archer"): .57, ("units_foe", "bone_guard"): .56,
        ("camps_residents_wc", "cart_skeleton"): .57,
    }
    lines = [f'\t"{key}": {{']
    for name, x, y, w, h in rows:
        a = np.array(dest.getchannel("A").crop((x, y, x+w, y+h)))
        foot_y = int(np.nonzero(a > 100)[0].max()+1)
        foot_x = round(w * centers.get((key, name), .5), 1)
        lines.append(f'\t\t"{name}": [Rect2({x}, {y}, {w}, {h}), Vector2({foot_x}, {foot_y})],')
    lines.append("\t},")
    CELLS.extend(lines)
    print(key, dest.size, flush=True)


CELLS = []


def cut_piece(src, factor, points):
    pts = np.asarray(points).reshape(-1, 2) * factor
    l, t = pts.min(axis=0)
    w, h = pts.max(axis=0) - [l, t]
    mask = Image.new('L', (4*w, 4*h))
    ImageDraw.Draw(mask).polygon(((pts-[l, t])*4).ravel().tolist(), fill=255)
    clip = np.asarray(mask.resize((w, h), Image.Resampling.BOX), dtype=np.uint16)
    tile = np.array(src.crop((l, t, l+w, t+h)))
    tile[:, :, 3] = tile[:, :, 3]*clip//255
    tile[tile[:, :, 3] < 10] = 0
    art = Image.fromarray(tile)
    x, y, end, bottom = tight(art)
    return art.crop((x, y, end, bottom)), (l+x)/factor, (t+y)/factor


def rig_sheet(plates):
    parts = []
    for name, (key, points) in PARTS.items():
        factor = 2 if key in ("W", "C") else 1
        piece, l, t = cut_piece(plates[key], factor, points)
        parts.append((name, piece, l, t, factor))
    parts.sort(key=lambda row: -row[1].height)
    atlas = Image.new("RGBA", (1536, 768))
    x = y = 12
    row_h = 0
    lines = []
    for name, tile, l, t, factor in parts:
        w, h = tile.size
        if x+w+12 > atlas.width:
            x = 12
            y += row_h+24
            row_h = 0
        assert y+h+12 <= atlas.height, name
        atlas.paste(tile, (x, y))
        lines.append(f'\t"{name}": [Rect2({x}, {y}, {w}, {h}), Rect2({l:g}, {t:g}, {w/factor:g}, {h/factor:g})],')
        row_h = max(row_h, h)
        x += w+24
    bleed(atlas).save(OUT/"bridge_pieces_wc.png", compress_level=7)
    print("rig", len(lines), y+row_h)
    return lines


def update_const(file, name, lines):
    # Export-safe: no raw JSON dependency or runtime file scan on Android.
    path = ARMY / "view" / file
    text = path.read_text(encoding="utf-8")
    body = f"const {name} := {{\n" + "\n".join(lines) + "\n}"
    text, count = re.subn(rf"const {name} := {{\n.*?\n}}", lambda _: body, text, flags=re.S)
    assert count == 1, name
    if text != path.read_text(encoding="utf-8"):
        path.write_text(text, encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path("D:/aigame/build"))
    root = parser.parse_args().source
    bridge = root/"nightwatch-bridge/project/art"
    studio = root/"nightwatch-art-studio/art"
    gen = root/"v11-gen-art"
    OUT.mkdir(exist_ok=True, parents=True)
    CELLS.clear()
    plates = grid_plates(root, bridge, studio, gen)
    update_const("army_wc_rig.gd", "CUTS", rig_sheet(plates))
    update_const("army_theme.gd", "CELLS", CELLS)
    scenes = scene_plates(root, bridge, studio, gen)
    print(len(scenes), "scenes")
    for f in OUT.iterdir():
        if f.suffix in (".webp", ".png"):
            assert max(Image.open(f).size) <= 4096, f


# Bridge 03/04 authoring coordinates. B uses 1254, C/W use 627,
# G uses the 500px colossus panel at (1250,60) on the 1800px study.
PARTS = {
    "femur": ("B", [183,246,212,248,227,268,265,294,244,317,228,314,218,292,204,272,186,265]),
    "tibia": ("B", [232,309,250,303,280,350,268,382,249,376,249,359,233,327]),
    "foot": ("B", [1044,356,1074,348,1115,363,1116,382,1042,382]),
    "upper_arm": ("B", [146,213,148,198,185,159,203,151,214,174,193,192,170,216]),
    "forearm": ("B", [120,252,142,212,157,196,174,207,154,239,153,258,133,268]),
    "fist": ("B", [113,263,125,257,140,255,146,257,162,273,158,290,113,291]),
    "hand": ("B", [278,204,317,204,317,253,278,253]),
    "archer_skull": ("B", [911,85,951,21,1032,18,1067,38,1076,110,1058,145,1023,154,997,149,959,162,920,130]),
    "skull": ("B", [105,93,128,20,189,11,271,17,286,78,290,134,261,153,222,145,207,139,193,153,127,167]),
    "wing": ("W", [7,63,15,28,78,5,97,18,85,30,82,47,87,63,96,72,111,80,107,89,78,98,64,112,36,94,18,106,25,58]),
    "pelvis": ("B", [182,223,203,219,217,230,239,233,242,254,220,269,184,245]),
    "ribs": ("B", [192,150,208,136,229,148,247,170,255,212,232,216,225,237,204,240,215,215,188,211,201,178]),
    "bow_top": ("B", [1090,67,1120,49,1110,83,1163,141,1150,164,1130,166,1131,139,1094,96]),
    "bow_base": ("B", [1127,193,1154,194,1156,230,1103,294,1117,310,1087,307,1084,289,1132,226]),
    "greave_thigh": ("B", [1083,662,1126,694,1141,710,1118,735,1082,747,1075,709]),
    "greave_shin": ("B", [1096,721,1125,711,1146,740,1135,766,1090,765,1081,749]),
    "greave_foot": ("B", [1087,750,1135,739,1163,747,1177,777,1083,782]),
    "cuirass": ("B", [956,585,1002,528,1109,541,1141,589,1104,665,1090,697,1099,751,1038,737,1045,711,986,693,978,646]),
    "helm": ("B", [964,482,976,442,1060,433,1091,467,1143,495,1147,553,1126,618,1062,601,1019,563,994,538,985,524,1004,501,1011,485]),
    "pauldron": ("B", [877,600,921,528,981,512,1020,547,1027,609,1002,639,984,628,944,602,904,606]),
    "steel_arm": ("B", [904,601,951,584,1002,610,966,660,909,680,879,655]),
    "steel_cuff": ("B", [882,628,927,615,973,651,999,687,965,731,919,710,870,680]),
    "steel_glove": ("B", [1153,656,1204,656,1204,712,1153,712]),
    "spider_leg": ("C", [303,143,309,130,316,129,324,135,332,150,335,162,335,175,326,175,322,157,316,147,308,149]),
    "spider": ("C", [246,104,259,66,297,49,342,53,368,88,359,130,346,152,333,143,306,151,289,147,270,118,248,111]),
    "wolf_tail": ("B", [16,527,137,515,176,588,157,614,124,629,38,625,13,611]),
    "front_paw": ("B", [245,646,261,633,289,644,301,650,330,659,348,670,355,685,353,705,315,702,295,678,267,686,255,674]),
    "rear_paw": ("B", [38,685,73,653,95,633,122,628,138,645,113,663,103,665,78,701,54,710]),
    "wolf_body": ("B", [119,635,144,578,190,573,230,546,272,588,263,650,239,674,173,645,148,668,123,669,107,654]),
    "wolf_head": ("B", [192,562,242,524,252,493,314,488,366,533,390,596,384,636,314,638,281,629,255,661,248,642,228,646,228,619,214,618,234,591,192,585]),
    "giant_thigh": ("G", [147,345,177,301,190,281,224,293,252,323,233,354,201,389,153,379]),
    "giant_shin": ("G", [133,355,161,337,200,355,216,399,207,434,219,467,146,459,153,420]),
    "giant_knee": ("G", [135,371,142,347,165,341,212,357,214,388,175,404,143,395]),
    "giant_foot": ("G", [109,481,124,460,155,435,181,434,222,443,219,477,169,490,116,487]),
    "giant_arm": ("G", [339,123,390,116,424,163,419,190,450,208,433,248,388,247,351,197,333,165]),
    "giant_fist": ("G", [365,297,411,312,419,354,390,385,351,390,316,353,318,320]),
    "giant_cuff": ("G", [360,221,400,211,431,220,455,243,445,277,423,327,392,332,345,300,360,266]),
    "giant_near": ("G", [279,100,294,60,318,36,338,38,354,53,377,64,401,58,397,85,414,112,427,136,399,147,353,178,315,174,279,151]),
    "giant_far": ("G", [96,165,101,133,104,100,124,101,147,68,168,58,194,75,164,167,128,186]),
    "giant_hip": ("G", [187,239,292,217,341,251,340,288,298,329,273,348,234,344,195,306]),
    "giant_chest": ("G", [147,130,163,74,193,40,276,48,300,55,288,149,345,172,339,224,284,261,224,282,176,248,152,216]),
    "giant_head": ("G", [172,73,183,44,203,20,224,22,249,36,261,73,246,110,202,132,178,118]),
}

if __name__ == "__main__":
    main()
