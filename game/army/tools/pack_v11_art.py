"""Rebuild the V0.11 plates from the approved local studies, never the simulation.

Python 3.13, Pillow 12.1.1, numpy 2.5.5. Optional --source points at the
read-only build directory. All output belongs to the checkout of this script.
Run Godot --headless --path game --import afterwards.
"""
import argparse
from collections import defaultdict
from io import BytesIO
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
    "graft_parts_wc": "thorn_shell giant_heart venom_sac iron_plate keen_eye soul_siphon",
    "fusion_parts_wc": ("bone_marrow wolf_fang leech_fang frost_touch volatile_core web_silk_body "
                        "cuirass_heart rib_heart plate_beast rib_venom combo_silk_heart combo_shell_silk"),
    "landmarks_wc": "king wolf silk iron tomb",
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
    "fusion_wolf_fang": [(144, 150), (179, 254), (158, 199)],
    "fusion_web_silk_body": [(318, 328), (329, 295)],
    "graft_venom_sac": [(123, 89), (99, 133)],
    "graft_soul_siphon": [(267,137)],
    "landmark_silk": [(167,119), (379,154), (106,353), (76,332), (126,313), (390,309)],
    "archer": [(269, 139), (267, 225), (264, 179), (199, 158), (152, 159), (233, 177), (90, 359)],
    "wing": [(186, 112)],
    # Enemy v2 is a 1024 square. The bowstring crosses the face, the
    # spear crosses both arms and the axe haft crosses the cuirass.
    "red_archer": [(111, 132), (119, 218), (134, 169), (188, 187)],
    "brute": [(125, 207), (165, 301)], "necromancer": [(310, 226)],
    "bone_guard": [(164, 203), (193, 212), (244, 202), (260, 214), (209, 245)],
    "armored": [(215, 79), (240, 223)],
    "enemy_spider": [(109, 168), (90, 194), (256, 194)],
    "enemy_brute": [(244, 187), (60, 270), (74, 213), (182, 192), (272, 209)],
    "enemy_mage": [(78, 167)],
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
    elif name == "graft_soul_siphon":
        draw.ellipse((161, 146, 390, 401), 1)
        draw.polygon([250,154, 290,154, 290,177, 336,206, 335,218, 326,224, 317,307,
                      323,313, 322,323, 293,340, 270,369, 248,343, 213,323, 217,308,
                      210,226, 203,219, 203,207, 250,177], 0)
    elif name == "landmark_silk":
        # Isolate the fine webs in the forks. Keep the dark hollow opaque.
        for web in (
                [124,91, 178,105, 192,138, 157,132, 145,140, 145,103],
                [219,105, 303,90, 304,107, 246,165, 229,160, 218,147],
                [359,116, 419,155, 355,175, 369,147],
                [98,190, 112,166, 138,162, 153,162, 178,165, 199,198,
                 193,231, 143,258, 118,286, 103,264],
                [348,213, 391,191, 455,199, 437,211, 407,197, 401,308,
                 382,327, 364,290, 353,273, 329,256],
                [38,330, 138,282, 137,313, 94,330, 70,349],
                [387,322, 393,298, 468,323, 469,353, 422,322]):
            draw.polygon(web, 1)
        draw.polygon([140,160, 148,160, 147,191, 158,205, 154,230, 144,240, 130,229, 130,203, 139,190], 0)
    elif name == "landmark_wolf":
        draw.polygon([336,100, 366,127, 368,188, 339,207, 349,190, 331,163, 313,149], 1)
        draw.rectangle((357, 135, 367, 160), 0)
    elif name == "landmark_tomb":
        draw.polygon([2,579, 190,570, 189,719, 181,704, 169,677, 143,653,
                      123,676, 117,692, 120,709, 68,732, 7,726], 1)
        draw.polygon([901,617, 1018,615, 1018,816, 942,795, 906,745], 1)
    elif name == "soul_siphon":
        draw.ellipse((44, 118, 462, 495), 1)
        draw.polygon([174,204, 321,204, 351,319, 340,366, 312,398, 326,420,
                      298,437, 252,443, 201,438, 169,421, 181,393, 151,356, 143,319], 0)
    elif name == "enemy_mage":
        # Keep the red corona, but exclude the cage, hand and sleeve.
        draw.ellipse((14, 173, 130, 289), 1)
        draw.polygon([49,198, 74,172, 136,165, 136,204, 115,228, 104,219,
                      104,242, 109,253, 81,265, 51,253, 55,241, 53,202], 0)
    elif name in ("boss_crypt_lich", "lantern_path"):
        if name == "lantern_path":
            lamps = [(229, 363, 48, 81), (469, 289, 48, 81)]
        else:
            lamps = [(155, 336, 40, 60)]
        for x, y, w, h in lamps:
            draw.ellipse((x-160, y-160, x+160, y+160), 1)
            draw.polygon([x-w,y-h+22, x,y-h-4, x+w,y-h+22, x+w-6,y+h-8,
                          x,y+h, x-w+6,y+h-8], 0)
        if name != "lantern_path":
            draw.polygon([118,173, 278,167, 373,473, 252,429, 200,266, 113,244], 0)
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
        if name.startswith(("graft_", "landmark_", "fusion_")) or name in GRIDS["structures_wc"].split() or (not png and name in GRIDS["units_foe"].split()+["red_archer"]):
            # Suppress JPEG chroma ringing along the ink, keeping the deep
            # shadows of the arch, windows and rubble behind the contour.
            lo, hi, tolerance = 12, 24, 15
        if name == "fusion_plate_beast":
            # Preserve the underside of the last rolled steel plate.
            lo, hi, tolerance = 8, 16, 9
        flood = connected((distance <= tolerance) | gate | light)
        if name in ("fusion_rib_heart", "fusion_rib_venom", "fusion_combo_silk_heart"):
            # Each crossing thread splits the paper between ribs again. Seed
            # enclosed runs only on these three open cages, never on steel.
            flood |= connected(distance <= 11, 9)
        outside = dilate(flood & (distance <= tolerance))
        ramp = np.clip((distance-lo)/(hi-lo), 0, 1)
        if name == "archer":
            ramp = np.where(tolerance > hi, np.clip((distance-15)/10, 0, 1), ramp)
        alpha = np.where(outside, ramp*ramp*(3-2*ramp), 1)
        if name == "fusion_web_silk_body":
            # Beyond the nozzle the thin silver filaments are the only ink.
            y, x = np.indices(alpha.shape)
            threads = (x >= 299) & (y >= 271) & (x+y > 596)
            alpha[threads] = np.clip((delta.max(2)[threads]-6)/145, 0, 1)
        if name == "red_archer":
            # The dark rim of the lower bowstring runs through the key
            # color every few pixels. Follow the continuous pale strand.
            y, x = np.indices(alpha.shape)
            strand = (y >= 218) & (y <= 265) & (np.abs(x-160+.78*(y-219)) <= 1.8)
            alpha[strand] = 1
        if light.any():
            intensity = np.clip((delta.max(2)-9)/150, 0, 1)
            # Extend into smooth spill bounding the light, stopping at ink.
            spill = (delta.min(2) > -6) & (distance < 88)
            glow = (light & (delta.min(2) > -6)) | (spill & connected(spill | light) & dilate(light, 17))
            if name.startswith(("landmark_", "graft_")):
                glow = light & (delta.min(2) > -6)
                intensity = np.clip((delta.max(2)-7)/115, 0, 1)**.77
            elif name == "enemy_mage":
                glow &= light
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


def finish_ink(img, refinement=False, fusion=False):
    """Recover clipped JPEG edge pigments before the six-pixel extrusion."""
    pixels = np.array(img)
    rgb, alpha = pixels[:, :, :3], pixels[:, :, 3]
    edge = (alpha > 0) & dilate(alpha == 0)
    rim = np.maximum(rgb[edge], np.array([6, 7, 9], dtype='uint8'))
    # Near-navy surviving at a cut line is a mixed texel. Neutralize the
    # chroma only at that boundary, retaining internal blue fur and armour.
    paper = np.max(np.abs(rim.astype('int16')-[11, 23, 35]), axis=1) < 6
    if refinement:
        for key in ([11, 23, 35], [16, 29, 42], [15, 28, 41]):
            paper |= np.max(np.abs(rim.astype('int16')-key), axis=1) <= 6
    if fusion:
        for key in ([14, 29, 43], [13, 25, 37], [14, 26, 38]):
            paper |= np.max(np.abs(rim.astype('int16')-key), axis=1) <= 6
    rim[paper] = [20, 19, 24]
    rgb[edge] = rim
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


# Painted lamp pixel, terrace stretch and flag position relative to the lamp.
# Each expanded canvas is a separate study, not a center crop of the short one.
DECK = {
    "crossing": ((258, 256), (427, 268), 1.18, 1.12, 220, 194),
    "iron": ((259, 238), (422, 240), .88, .79, 157, 137),
    "king": ((231, 283), (406, 299), 1.03, 1.05, 202, 171),
    "silk": ((299, 259), (467, 263), 1.06, 1.14, 202, 190),
    "tomb": ((355, 293), (514, 293), .90, .80, 161, 146),
    "wolf": ((381, 373), (544, 379), .82, .73, 146, 130),
}


def empty_terrace(im, donor, name, wide):
    """Reuse the empty stone path in the approved departure study.

    Work in local lamp coordinates, masking out the tree roots, scutes,
    traveller and landscape. Inpaint only the towers, flags and smoke
    above the new silhouette, preserving the valley's own sky/cliff hue.
    """
    cal = DECK[name]
    x, y = cal[wide]
    sx, sy, flag, peak = cal[2:]
    box = (x, y-210, x+550, y+160)
    patch = im.crop(box)
    # Independent tower masks. In particular the silk/king tiles have a
    # larger gap between the lantern and the first house than crossing.
    right = {"silk":374, "king":367}.get(name, round(448*sx/1.18))
    start = {"silk":112, "king":107}.get(name, round(101*sx/1.18))
    mask = Image.new("L", patch.size)
    pen = ImageDraw.Draw(mask)
    def sky(poly):
        pen.polygon([(round(u), round(210+v)) for u, v in poly], 255)
    sky([(start-7,0), (start+10,-peak*.30), (flag*.74,-peak*.37),
         (flag*.74,-peak*.51), (flag*.83,-peak*.58), (flag*.83,-peak*.78),
         (flag-10,-peak*.84), (flag-10,-peak-7), (flag+peak*.37,-peak-7),
         (flag+peak*.38,-peak*.84), (flag+peak*.20,-peak*.80),
         (flag+peak*.20,-peak*.62), (right*.91,-peak*.63),
         (right+18,-peak*.62), (right+42,-peak*.29), (right+52,-5),
         (right+24,19), (right-10,24), (start+18,14)])
    sky([(flag+8,-peak*.31), (flag+peak*.27,-peak*.77),
         (flag+peak*.85,-peak*.91), (flag+peak*.79,-peak*.66),
         (flag+peak*.55,-peak*.53), (flag+peak*.41,-peak*.32)])
    if name in ("silk", "king"):
        sky([(right-50,6), (right-28,-peak*.16), (right+peak*.37,-peak*.39),
             (right+peak*.65,-peak*.37), (right+peak*.34,-peak*.20), (right,18)])
    if name in ("king", "silk"):
        sky([(start, -13), (start+20, -peak*.40), (flag*.8, -peak*.35), (flag*.82, 0)])
    if name == "crossing":
        sky([(right-18,-86), (right+65,-55), (right+66,34), (right-12,16)])
    if name == "wolf":
        sky([(flag+65,-78), (flag+69,-95), (flag+169,-128), (flag+160,-102)])
    # Solve on a reduced grid, extending local cloud colours from all
    # sides. Restore the paper grain with a high-pass sample of clean sky.
    size = (110, 74)
    active = np.asarray(mask.filter(ImageFilter.MaxFilter(9)).resize(size)) > 15
    base = np.array(patch.resize(size), np.float32)
    base[active] = np.median(base[:24], axis=(0, 1))
    # Keep the lower edge of the solve in sky colours even where the
    # previous terrace would otherwise bleed brown into blue mist.
    ledge = active & (np.indices(active.shape)[0] >= 40)
    active[ledge] = False
    if name == "wolf":
        base[ledge] = np.median(base[:31, 18:65], axis=(0, 1))
    else:
        base[ledge] = np.median(base[28:38, -9:], axis=(0, 1))
    for _ in range(420):
        a = np.pad(base, ((1, 1), (1, 1), (0, 0)), "edge")
        avg = (a[2:, 1:-1]+a[:-2, 1:-1]+a[1:-1, 2:]+a[1:-1, :-2])*.25
        base[active] = avg[active]
    clouds = np.array(Image.fromarray(base.astype('uint8')).resize(patch.size, Image.Resampling.BICUBIC), float)
    sky_sample = donor.crop((0, 0, 260, 124))
    detail = np.array(sky_sample, float)-np.asarray(sky_sample.filter(ImageFilter.GaussianBlur(6)))
    clouds += np.pad(np.clip(detail, -16, 16), ((0, 246), (0, 290), (0, 0)), "reflect")*.85
    # Feather outwards, leaving no trace of a roof or flag at the edge.
    surround = mask.filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(5))
    alpha = np.maximum(np.asarray(mask.filter(ImageFilter.GaussianBlur(1))), np.asarray(surround))
    # The right edge of the lantern tree overlaps the upper mask on
    # several studies. Keep the crown and the trunk entirely original.
    yy, xx = np.indices(alpha.shape)
    top = np.maximum(xx-flag*.73, yy-(210-peak*.41))
    feather = np.clip(np.minimum(top/10+.4, (xx-start+10)/9), 0, 1)
    alpha = (alpha*feather).round().astype("uint8")
    patch.paste(Image.fromarray(clouds.clip(0, 255).astype('uint8')), mask=Image.fromarray(alpha))
    # Trace the silhouette of the painted masonry, feather only the lower
    # transition into the neighbouring moss and shell plates.
    terrace = donor.crop((347, 132, 847, 382))
    edge = Image.new("L", terrace.size)
    line = [(80,112), (96,98), (107,91), (108,86), (118,80), (118,69),
            (137,64), (142,65), (142,70), (150,67), (150,61), (177,56),
            (183,58), (184,62), (189,62), (194,68), (211,68), (211,74),
            (229,73), (260,75), (264,69), (274,67), (277,60), (293,59),
            (301,62), (315,63), (321,59), (339,63), (343,67), (343,73),
            (353,76), (358,90), (366,96), (370,96), (373,85), (384,91),
            (388,108), (415,129), (433,157)]
    ImageDraw.Draw(edge).polygon(line+[(434,250), (0,250), (0,112)], 255)
    lower = Image.new("L", terrace.size)
    ImageDraw.Draw(lower).polygon([(56,140), (93,112), (97,34), (425,28),
        (413,107), (403,136), (392,157), (357,186), (261,194), (99,205), (52,193)], 255)
    if name not in ("king", "silk"):
        ImageDraw.Draw(lower).polygon([(321, 51), (432, 39), (431, 166), (335, 177)], 255)
    coverage = np.asarray(edge.filter(ImageFilter.GaussianBlur(.55)), float)
    coverage *= np.clip((np.asarray(lower.filter(ImageFilter.GaussianBlur(4)), float)-10)/228, 0, 1)
    size = round(500*sx), round(250*sy)
    patch.paste(terrace.resize(size, LANCZOS), (0, 210-round(100*sy)),
                Image.fromarray(coverage.round().astype('uint8')).resize(size, LANCZOS))
    im.paste(patch, box)
    return im


def wide_departure(im):
    # Hold the turtle and tomb at native scale. Extend the far valley
    # by sampling the open slopes with a gently rising horizon.
    y, x = np.indices((720, 1600))
    u = x-160
    left = np.clip((63-u)/223, 0, 1)
    right = np.clip((u-1075)/364, 0, 1)
    xx = u + 95*left**1.4 - 113*right**1.5
    rise = np.maximum(xx-1250, 0)
    yy = y + np.maximum(16-xx, 0)*.40 + rise*(.24+.47*np.clip((y-321)/160, 0, 1))
    xx = 1250-np.abs(1234-np.abs(xx-16))
    # Fold the mist a second time at the edge of the valley before the
    # distant crown can enter the left margin. Preserve the paper grain.
    xx -= np.where(u < 0, np.maximum(xx-57, 0)*2, 0)
    yy = 719-np.abs(719-yy)
    ix, iy = xx.astype(int), yy.astype(int)
    dx, dy = (xx-ix)[:, :, None], (yy-iy)[:, :, None]
    src = np.pad(np.asarray(im), ((0, 1), (0, 1), (0, 0)), "edge")
    rgb = ((1-dx)*src[iy, ix]+dx*src[iy, ix+1])*(1-dy)
    rgb += ((1-dx)*src[iy+1, ix]+dx*src[iy+1, ix+1])*dy
    # Displace the upper wash independently through the corner.
    corner = np.asarray(im.crop((18, 1, 180, 193)).transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    cy, cx = np.indices(corner.shape[:2])
    blend = np.clip((150-cx)/78, 0, 1)*np.clip((190-cy)/76, 0, 1)
    rgb[:192, :162] += (corner-rgb[:192, :162])*blend[..., None]
    # A foreground slope and pine canopy screen the continuation of the
    # bridge. Fade through the mist, never mirror a bridge or a tower.
    forest = np.asarray(im.crop((1080, 273, 1258, 539)).resize((235, 541), LANCZOS))
    fy, fx = np.indices(forest.shape[:2])
    blend = np.clip((170-fx-.13*(fy-265))/54, 0, 1)*np.clip(fy/140, 0, 1)
    blend = np.maximum(blend, np.clip((203-fx)/47, 0, 1)*np.clip((fy-128)/66, 0, 1))
    rgb[179:, :235] += (forest-rgb[179:, :235])*blend[..., None]
    # Break the reflection at the right-hand pine line with a second
    # staggered stand taken from the lower valley.
    pines = np.asarray(im.crop((1075, 415, 1259, 561)).resize((188, 158), LANCZOS))
    py, px = np.indices(pines.shape[:2])
    weight = np.clip((px-37)/39, 0, 1)*np.clip((py+px*.41-70)/44, 0, 1)
    weight *= np.clip((157-py)/35, 0, 1)
    rgb[398:556, -188:] += (pines-rgb[398:556, -188:])*weight[..., None]
    return Image.fromarray(rgb.round().astype("uint8"))


def save_plate(img, path, **opts):
    # Keep identical resources untouched so a new sheet does not invalidate
    # the entire Android import cache.
    data = BytesIO()
    img.save(data, format=path.suffix[1:].upper(), **opts)
    if not path.exists() or path.read_bytes() != data.getvalue():
        path.write_bytes(data.getvalue())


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
    departure = Image.open(root/"v11-refinement-raw"/"victory_departure_scene_1797474142786.jpg")
    departure = departure.convert("RGB").resize((1280, 720), LANCZOS)
    for key, src in plates.items():
        size = (1800, 772) if key == "hub_20x9" else (1600, 900)
        if key.startswith("migrate_"):
            size = (1600 if key.endswith("_wide") else 1280, 720)
        elif key.startswith(("lord_", "boss_")):
            size = (640, 360)
        im = {"battle_valley": valley, "citadel_courtyard": city}.get(key)
        if im is None:
            im = ImageOps.fit(Image.open(src).convert("RGB"), size, LANCZOS)
        if key.startswith("migrate_"):
            empty_terrace(im, departure, key.split("_")[1], key.endswith("_wide"))
        save_plate(im, OUT/(key+".webp"), quality=89, method=6)
    save_plate(departure, OUT/"victory_departure.webp", quality=89, method=6)
    save_plate(wide_departure(departure), OUT/"victory_departure_wide.webp", quality=89, method=6)
    return list(plates)+["victory_departure", "victory_departure_wide"]


def grid_plates(root, bridge, studio, gen):
    sources = {
        "units_ally": bridge/"balanced.png",
        "units_foe": root/"v11-refinement-raw"/"enemy_spritesheet_3x3_v2_1797474170911.jpg",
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
        elif key == "units_foe":
            assert original.size == (1024, 1024)
            plates["E"] = paper
        cell = 256 if n == 4 or key == "relics_wc" else 512
        side = cell*n
        dest = Image.new("RGBA", (side, side))
        for i, name in enumerate(names):
            col, row = i % n, i // n
            use_c = key == "units_ally" and name in ("spider", "bat")
            bounds = xs[col], ys[row], xs[col+1], ys[row+1]
            src = (round_plate if use_c else original).crop(bounds)
            label = "red_archer" if key == "units_foe" and name == "archer" else name
            if name == "bone_thrall":
                # Bone marrow summons a friendly minion. Slot nine on E
                # is a werewolf, so derive this portrait from B's bare jog.
                art = plates["B"].crop((0, 0, 418, 418))
                art = art.resize((383, 418), LANCZOS)
            else:
                art = matte(src, label, file.suffix == ".png")
                (plates["C"] if use_c else paper).paste(art, bounds)
            limit = cell - (40 if cell == 512 else 24)
            if name == "bone_thrall":
                limit = 410
            piece = fit_rgba(art, (limit, limit))
            dest.paste(piece, (col*cell+(cell-piece.width)//2, row*cell+(cell-piece.height)//2))
        if key == "units_boss":
            plates["G"] = paper.resize((1800, 1800), LANCZOS).crop((1250, 60, 1750, 560))
            plates["A"] = dest.crop((0, 0, 512, 512))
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
    refinement_grids(root/"v11-refinement-raw")
    fusion_grid(root/"v11-refinement-raw")
    return plates


def refinement_grids(raw):
    grafts = Image.open(raw/"graft_attachments_3x2_v1.jpg").convert("RGB")
    keeps = Image.open(raw/"landmark_bastions_2x2_final_1797474240324.jpg").convert("RGB")
    crypt = Image.open(raw/"landmark_tomb_crypt_v1.jpg").convert("RGB")
    for key, src, cols, size, prefix in (
            ("graft_parts_wc", grafts, 3, 416, "graft_"),
            ("landmarks_wc", keeps, 2, 512, "landmark_")):
        names = GRIDS[key].split()
        atlas = Image.new("RGBA", (1536, 1024))
        for i, name in enumerate(names):
            x, y = i % cols * size, i // cols * size
            cell = crypt if name == "tomb" else src.crop((x, y, x+size, y+size))
            art = fit_rgba(matte(cell, prefix+name), (472, 472))
            atlas.paste(art, (i%3*512+(512-art.width)//2, i//3*512+(512-art.height)//2))
        save_grid(atlas, key, 512, names)


def fusion_grid(raw):
    sources = [Image.open(raw/f"fusion_{study}_3x2_v1.jpg").convert("RGB")
               for study in ("companion_grafts", "host_specials")]
    names = GRIDS["fusion_parts_wc"].split()
    atlas = Image.new("RGBA", (2048, 1536))
    for i, name in enumerate(names):
        src = sources[i//6]
        assert src.size == (1248, 832)
        x, y = i % 3 * 416, i % 6 // 3 * 416
        art = fit_rgba(matte(src.crop((x, y, x+416, y+416)), "fusion_"+name), (472, 472))
        atlas.paste(art, (i%4*512+(512-art.width)//2, i//4*512+(512-art.height)//2))
    save_grid(atlas, "fusion_parts_wc", 512, names)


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
    if key in ("structures_wc", "units_foe", "graft_parts_wc", "landmarks_wc", "fusion_parts_wc"):
        # Unmixing and Lanczos can clip translucent ink to black. Recover its
        # pigment from nearby opaque paint *before* the six-texel RGB bleed.
        pixels = np.array(dest)
        rgb, alpha = pixels[:, :, :3], pixels[:, :, 3]
        clipped = (alpha > 0) & (alpha < 220) & (rgb.max(2) < 18)
        pigment = np.asarray(dest.convert("RGBa").filter(ImageFilter.BoxBlur(1)).convert("RGBA"))
        rgb[clipped] = np.maximum(pigment[:, :, :3][clipped], [8, 9, 12])
        dest = Image.fromarray(pixels)
    if key in ("units_foe", "graft_parts_wc", "landmarks_wc", "fusion_parts_wc"):
        dest = finish_ink(dest, refinement=key != "units_foe", fusion=key == "fusion_parts_wc")
    dest = bleed(dest)
    save_plate(dest, OUT/(key+".png"), compress_level=7)
    # Godot pixel coordinates, anchor relative to the tight region's top left.
    # Use sole center, not weapon / cape center, for asymmetric standing poses.
    centers = {
        ("units_ally", "archer"): .33, ("units_ally", "skeleton"): .53,
        ("units_ally", "necromancer"): .46, ("units_boss", "boss_alpha_wolf"): .54,
        ("units_boss", "boss_crypt_lich"): .59,
        # Midpoints of the two planted soles (outermost contact pair
        # for quadrupeds), relative to the tight ink bounds on E.
        ("units_foe", "bone_guard"): .67, ("units_foe", "armored"): .625,
        ("units_foe", "wolf"): .47, ("units_foe", "archer"): .59,
        ("units_foe", "enemy_spider"): .49, ("units_foe", "enemy_brute"): .53,
        ("units_foe", "enemy_mage"): .60, ("units_foe", "bone_thrall"): .53,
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


def weapon_plate(source):
    """Reconstruct the haft behind both hands from its exposed grain.

    Periodically copy a clean run parallel to the shaft. Keep its ferrules,
    wraps and blade; the articulated hands render over the new grips.
    """
    pixels = np.array(source)
    for start, stop, sample, period, dy, y0 in ((111, 265, 143, 34, 11, 207), (445, 612, 494, 37, 15, 206)):
        for x in range(start, stop):
            turns = (x-sample)//period
            y = round(y0+(x-sample)*dy/period)
            offset = y-turns*dy
            pixels[y-13:y+13, x] = pixels[offset-13:offset+13, x-turns*period]
    return Image.fromarray(pixels)


def brute_plate(source, enemy):
    """Restore the shin hidden behind the knuckles before separating the arm."""
    result = source.copy()
    if enemy:
        shin, _, _ = cut_piece(source, 1, [792,578, 819,579, 830,634, 815,637, 799,631])
        result.paste((0, 0, 0, 0), (906, 591, 932, 635))
        result.alpha_composite(shin, (888, 585))
    else:
        shin, _, _ = cut_piece(source, 1, [193,1092, 223,1076, 252,1085, 268,1194,
                                          179,1194, 180,1146])
        ImageDraw.Draw(result).polygon([119,950, 153,898, 182,918, 155,935,
                                        143,962, 124,996, 122,1014, 103,993], (0,0,0,0))
        result.paste((0, 0, 0, 0), (65, 1093, 181, 1204))
        result.alpha_composite(ImageOps.mirror(shin), (94, 1078))
    return result


def rig_sheet(plates):
    plates["H"] = weapon_plate(plates["E"])
    plates["ally_brute"] = brute_plate(plates["B"], False)
    plates["enemy_brute"] = brute_plate(plates["E"], True)
    # In the bat painting the open triangle between the ear and wing
    # is enclosed. Exclude it from both moving cuts.
    pen = ImageDraw.Draw(plates["C"])
    pen.polygon([554,556, 571,578, 598,591, 620,593, 609,602, 580,595], (0,0,0,0))
    # The crescent matte on the portrait has one hairline passage in the
    # shoulder. Continue its fur across the moving layers' overlap.
    alpha = np.array(plates["A"])
    y, x = np.nonzero(alpha[273:312, 176:238, 3] < 245)
    alpha[y+273, x+176] = alpha[y+269, x+176]
    plates["A"] = Image.fromarray(alpha)
    parts = []
    for name, (key, points) in PARTS.items():
        factor = 2 if key in ("W", "C") else 1
        piece, l, t = cut_piece(plates[key], factor, points)
        parts.append((name, piece, l, t, factor))
    parts.sort(key=lambda row: -row[1].height)
    atlas = Image.new("RGBA", (1536, 1536))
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
    save_plate(bleed(finish_ink(atlas)), OUT/"bridge_pieces_wc.png", compress_level=7)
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
    # E = v2 enemy ink, H = the same plate with uninterrupted grips.
    "foe_spear": ("H", [14,155, 93,162, 105,186, 298,249, 308,249, 305,265,
                        105,199, 95,207, 73,200]),
    "foe_axe": ("H", [342,131, 394,138, 448,119, 437,158, 429,173, 618,251,
                      660,263, 658,281, 607,264, 423,185, 418,201, 451,228, 401,236, 348,202]),
    "foe_helm": ("E", [459,53, 596,16, 661,68, 649,125, 593,113, 581,134, 565,155,
                       560,169, 528,185, 505,179, 485,156, 482,119, 461,103]),
    "foe_hood": ("E", [105,805, 130,707, 220,695, 294,727, 271,815, 237,824,
                       202,841, 174,851, 146,833, 119,824]),
    "foe_spider": ("E", [465,487, 477,436, 570,410, 639,449, 623,516, 590,504,
                         547,540, 518,566, 507,594, 490,609, 440,592, 443,572,
                         453,559, 449,543, 454,526, 474,503]),
    "foe_wolf_head": ("E", [695,176, 728,87, 803,89, 821,92, 813,145, 826,151,
                            810,154, 824,164, 815,167, 827,189, 808,189, 812,207,
                            796,200, 775,209, 753,246, 715,236]),
    "foe_wolf_body": ("E", [779,211, 801,192, 815,139, 814,105, 848,98, 948,161,
                            935,211, 921,230, 885,231, 864,246, 830,242, 819,260, 777,246]),
    "foe_wolf_tail": ("E", [919,163, 935,92, 1010,111, 1002,219, 946,211, 928,186]),
    "foe_wolf_front": ("E", [774,321, 803,271, 828,230, 859,234, 863,250,
                             836,277, 822,320]),
    "foe_wolf_rear": ("E", [910,251, 928,229, 957,238, 973,312, 927,316, 936,269]),
    "foe_wolf_shoulder": ("E", [817,225, 828,186, 860,183, 865,217, 859,237,
                                864,252, 843,266, 821,256, 825,243]),
    "foe_wolf_thigh": ("E", [892,187, 912,172, 936,188, 943,232, 954,248,
                             944,263, 916,262, 900,243, 894,222]),
    "foe_brute_arm": ("E", [883,433, 916,410, 1005,503, 1003,650, 920,639, 910,631,
                            909,622, 916,621, 921,603, 916,606, 915,619, 907,616,
                            906,599, 922,579, 920,534, 931,489]),
    "foe_brute_body": ("enemy_brute", [690,345, 890,348, 915,434, 905,458, 928,489,
                                        909,571, 928,619, 928,635, 957,651, 949,674, 690,674]),
    "brute_arm": ("B", [40,1109, 60,981, 117,955, 146,894, 185,887, 179,925,
                         147,951, 127,996, 111,1017, 118,1068, 143,1088, 137,1102,
                         183,1142, 182,1209, 44,1209]),
    "brute_body": ("ally_brute", [85,850, 268,811, 395,880, 378,1203, 76,1203, 92,1094,
                                   128,1093, 134,1069, 118,1027, 133,964, 99,969]),
    # C coordinates are half-resolution, like the ally spider.
    "bat_body": ("C", [270,221, 356,216, 359,266, 354,285, 358,305, 350,316,
                       337,318, 339,325, 328,344, 301,355, 279,350, 299,320,
                       297,302, 277,287]),
    "bat_wing": ("C", [214,255, 269,250, 284,290, 310,309, 292,332, 264,344, 221,335]),
    # A = wolf king on the packed boss grid. The crescent stays behind
    # the muzzle as the neck extends, with fur overlap at the shoulder.
    "alpha_mane": ("A", [10,18, 270,20, 276,228, 259,224, 269,245, 250,243,
                         249,285, 231,276, 215,311, 198,302, 177,336, 130,318, 10,285]),
    "alpha_body": ("A", [156,259, 215,210, 264,221, 378,208, 398,296, 405,352,
                         425,382, 453,490, 120,491, 132,348, 162,322]),
    "alpha_tail": ("A", [374,272, 410,254, 508,336, 500,400, 425,387, 403,367, 387,317]),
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
