"""Bake the hand and inventory layers, never a combinatorial recipe table."""
import sys
from pathlib import Path
import hashlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'s0'))
from render import FONTS, HASHES
from faces import *
from resvg_py import svg_to_bytes

# Keep the sequence identical to CardFace.KINDS. Only the static illustration
# is baked. Names and trait combinations follow the actual instance at runtime.
ORDER=['tower','warden','pulse','spider','armor','wolf','frost','bell','mint',
       'furnace','priest','raven','bind','heal','chain']
EXTRA={'armor':'ally','wolf':'ally','mint':'keep','furnace':'keep','raven':'ally','bind':'spell'}


def raven():
    def part(name):
        src=(ROOT/'game/art/units'/(name+'.svg')).read_text(encoding='utf8')
        return re.sub(r'^[\s\S]*?<svg\b[^>]*>|</svg>\s*$','',src)
    return (group(part('raven'),-2,39,1.39)+group(part('wing'),9,11,1.29,-4)
            +path('M15 55Q51 125 111 110L88 116 43 103 51 111 22 91Z','#333269')
            +path('M42 105L71 119M32 89Q44 102 72 109M40 76Q62 101 102 102','none','#98c2fd',2))


def stamp(key):
    return (circ(66,86,57,'#07162a',ICE,5)+circ(66,86,49,'@felt','#407da3',3)
            +use(key,21,41,.45))


def layers(deploy,tactic):
    # Cell 0..14 base, 15..29 stitched base, 30..44 detachable badges.
    cells=[build_face(k,art_only=True) for k in ORDER]
    for k in ORDER:
        ordinary=CARDS[k]
        CARDS[k]=(ordinary[0],'soul')
        cells.append(build_face(k,art_only=True))
        CARDS[k]=ordinary
    cells.extend(stamp(k) for k in ORDER)
    cells.append(group(use('silk'),14,15,.57))
    cells.append(use('tower',42,10,.28)+glow(70,65,44,19,'aqua',.78)
                 +stitch('M42 62Q69 78 99 62','#e7ffff',4,1,'1 5'))
    cells.append(path('M7 99Q26 64 53 99T126 80','none','#164378',6,.9)
                 +stitch('M7 99Q26 64 53 99T126 80',ICE,2)
                 +star(35,87,8,ICE)+star(93,107,8,ICE))
    cells.extend(gem(66,86,rate,blocked,3.3) for blocked in [False,True] for rate in [deploy,tactic])
    cells.append(box(2,1,128,168,'#070e1c',10,o=.34)
                 +path('M101 4L77 41 90 59 49 91 74 99 51 121','none','#f57158',2.4)
                 +group(box(-70,-13,140,26,'#422533',3,'#0e1018',2)+stitch('M-68 -9H68M-68 9H68',RED)
                   +path('M-9 -10L10 10M9 -10L-10 10','none',RED,5),66,81,1,-28))
    cells.append(box(1,1,130,168,'none',12,'#fff6be',3)+star(114,12,12,'#fffed5')+star(7,120,9,GOLD))
    for type_ in ['keep','soul']:
        tone=ICE if type_=='soul' else '#dfb976'
        frame=box(2,3,128,164,'@felt',12,tone,3)+box(7,8,118,154,'@warp',9,o=.5)
        frame+=stitch(angular('',9,10,114,150,7),tone,1.8,.96,'5 5')
        frame+=glow(66,84,62,77,type_+'Light',.69)
        frame+=diamond(66,13,6,tone,INK)+diamond(66,155,6,tone,INK)
        if type_=='soul':
            for x in [6,126]:
                for y in range(25,152,11):frame+=line(x-4,y+2,x+4,y-2,ICE,2)
        cells.append(frame)
    assert len(cells)==56
    return cells


def main():
    ink_files=[ROOT/'build'/name for name in FONTS]
    for filename,digest in zip(ink_files,HASHES):
        assert hashlib.sha256(filename.read_bytes()).hexdigest()==digest
    cfg=(ROOT/'game/data/cards.gd').read_text(encoding='utf8')
    costs=[int(re.search(r'const '+key+r'_COST := (\d+)',cfg)[1]) for key in ('DEPLOY','TACTIC')]
    defs=base_defs()+card_defs()
    for k,tag in EXTRA.items():
        CARDS[k]=(k,tag)
        if k=='wolf':continue
        defs+=define(k,raven() if k=='raven' else inline_svg(k))
    cells=layers(*costs)
    sheet=''.join(group(cell,4+i%8*140,4+i//8*180) for i,cell in enumerate(cells))
    svg=root_svg(1120,1260,defs,sheet)
    target=ROOT/'game/art/cards/soul_cards.png'
    target.parent.mkdir(parents=True,exist_ok=True)
    image=svg_to_bytes(svg_string=svg,zoom=1.5,font_files=list(map(str,ink_files)),skip_system_fonts=True)
    target.write_bytes(image)
    print('56 layers, 8 x 7, 1.5x', hashlib.sha256(image).hexdigest())


if __name__=='__main__':
    main()
