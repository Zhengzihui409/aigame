"""Vector building blocks. All positions use logical pixels, with y increasing downwards."""
from math import pi, sin, cos, radians
from pathlib import Path
from random import Random
from html import escape
import re

SRC = Path(__file__).resolve().parent
ROOT = SRC.parents[1]
IVORY = '#f3e5c9'
SILVER = '#b6c8d4'
GOLD = '#ffd784'
TEAL = '#58cdab'
ICE = '#a7ecff'
FIRE = '#ffa65b'
RED = '#ff8276'
INK = '#0a101c'
SERIF = 'Noto Serif CJK SC, STSong, SimSun, serif'
SANS = 'Noto Sans CJK SC Medium, Noto Sans CJK SC, Microsoft YaHei, sans-serif'


def f(a):
    return str(round(a, 2)).removesuffix('.0') if isinstance(a,float) else str(a)


def paint(v):
    return 'url(#'+v[1:]+')' if v.startswith('@') else v


def attr(fill, stroke, sw, opacity, extra):
    a = f' fill="{paint(fill)}"'
    if stroke: a += f' stroke="{paint(stroke)}" stroke-width="{f(sw)}"'
    if opacity!=1: a+=f' opacity="{f(opacity)}"'
    return a+' '+extra if extra else a


def path(d,c='none',s='',w=1,o=1,e=''):
    return f'<path d="{d}"'+attr(c,s,w,o,e)+'/>'


def box(x,y,w,h,c,r=0,s='',b=1,o=1,e=''):
    return f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" rx="{f(r)}"'+attr(c,s,b,o,e)+'/>'


def oval(x,y,a,b,c,s='',w=1,o=1,e=''):
    return f'<ellipse cx="{f(x)}" cy="{f(y)}" rx="{f(a)}" ry="{f(b)}"'+attr(c,s,w,o,e)+'/>'


def circ(x,y,r,c,*args,**kwargs):
    return oval(x,y,r,r,c,*args,**kwargs)


def line(x,y,u,v,c,w=1,o=1,e=''):
    return path(f'M{f(x)} {f(y)}L{f(u)} {f(v)}','none',c,w,o,e)


def points(data,c,s='',w=1,o=1):
    return path('M'+' '.join(f(x)+' '+f(y) for x,y in data)+'Z',c,s,w,o)


def group(body,x=0,y=0,k=1,rot=0,o=1,extra='',ky=None):
    t = f'translate({f(x)} {f(y)})'
    if rot:t+=f' rotate({f(rot)})'
    if k!=1 or ky is not None:t+=f' scale({round(k,5)} {round(k if ky is None else ky,5)})'
    a = f' opacity="{f(o)}"' if o!=1 else ''
    return f'<g transform="{t}"{a} {extra}>{body}</g>'


def use(key,x=0,y=0,k=1,rot=0,o=1,ky=None):
    return group(f'<use xlink:href="#{key}"/>',x,y,k,rot,o,ky=ky)


def layer(title,body):
    return f'\n<g inkscape:groupmode="layer" inkscape:label="{escape(title)}">\n{body}\n</g>\n'


def txt(x,y,msg,size=20,c=IVORY,serif=False,anchor='middle',space=0,shadow=0):
    font = SERIF if serif else SANS
    weight = 700 if serif else 500
    style=f'font-family="{font}" font-weight="{weight}" font-size="{size}" text-anchor="{anchor}" letter-spacing="{space}"'
    def run(b, color):
        return f'<text x="{f(x)}" y="{f(b)}" {style} fill="{color}">{escape(str(msg))}</text>'
    return (run(y+shadow,'#080d1b') if shadow else '')+run(y,c)


def grad(key,colors,axis='v'):
    radial=axis=='r'
    tag='radialGradient' if radial else 'linearGradient'
    coords={'v':'x2="0" y2="1"','h':'x2="1" y2="0"','d':'x2=".6" y2=".85"','r':''}[axis]
    body=''
    for i,val in enumerate(colors):
        c,*args=val.split('/')
        a=args[0] if args else '1'
        body+=f'<stop offset="{f(i/(len(colors)-1))}" stop-color="#{c}" stop-opacity="{a}"/>'
    return f'<{tag} id="{key}" {coords}>{body}</{tag}>\n'


def glow(x,y,rx,ry,key='aqua',o=1):
    return oval(x,y,rx,ry,'@'+key,o=o)


def star(x,y,r,c=IVORY,o=1):
    return group(path('M0 -10Q.85 -1.5 6 0Q.85 1.5 0 10Q-.85 1.5 -6 0Q-.85 -1.5 0 -10Z',c),x,y,r/10,o=o)


def diamond(x,y,r,c,s='',sw=1,ratio=1.35):
    return points([(x,y-r*ratio),(x+r,y),(x,y+r*ratio),(x-r,y)],c,s,sw)


def angular(key,x,y,w,h,cut=9):
    return f'M{x+cut} {y}h{w-2*cut}l{cut} {cut}v{h-2*cut}l-{cut} {cut}h-{w-2*cut}l-{cut} -{cut}v-{h-2*cut}Z'


def define(key,body):
    return f'\n<g id="{key}">{body}</g>\n'


def crop(key,body):
    return f'<g clip-path="url(#{key})">{body}</g>'


def inline_svg(key):
    # Original SVG modules have a shared 200 by 200 artboard.
    src = (SRC/'art'/(key+'.svg')).read_text(encoding='utf-8-sig')
    return re.sub(r'^[\s\S]*?<svg\b[^>]*>|</svg>\s*$', '',src)


def marks():
    rand=Random(146)
    out=''
    for color in ['#fdd4a4','#020112','#0b080b']:
        for width in [.55,1,1.8]:
            d=''
            for i in range(175):
                x,y=rand.randrange(96),rand.randrange(96)
                d+=f'M{x} {y}l{f(rand.uniform(.3,2.2))} {f(rand.uniform(-.6,.7))}'
            out+=path(d,'none',color,width,.33)
    return ('<pattern id="etch" width="96" height="96" patternUnits="userSpaceOnUse">'+out+'</pattern>'
            '<pattern id="warp" width="5" height="5" patternUnits="userSpaceOnUse">'+
            path("M0 0L5 5M-1 4l2 2M4 -1l2 2","none","#fff2c9",.75,.34)+
            path("M0 5L5 0M-1 1l2 -2M4 6l2 -2","none","#030312",1,.65)+'</pattern>')


def base_defs():
    out=marks()
    for name,col in [('aqua','54cdff'),('snow','c5faff'),('sea','37dbb8'),('coal','ff6618'),('warm','ffb347'),
                     ('red','ff3549'),('night','020612'),('haze','96c3e4'),('gold','ffdd8d')]:
        out+=grad(name,[col,col+'/.34',col+'/0'],'r')
    for name,colors in {
        'metal':'fff4c6 ad7343 f2d692 6c4536 c08c48',
        'steel':'f0efdb 9ca5b3 515771 242740 818595',
        'felt':'223748 172736 0c1726','velvet':'31374a 242437 121423',
        'rope':'e1b98a 987056 564045','button':'fff1ae f9c16c d68b39',
        'spirit':'edffff 93e7ff 4aa8f9 22609a',
        'ruby':'ffbd81 fa5354 8c1d45 340e28',
        'jade':'daf6bf 58cda0 26786c 153945',
        'flame':'fffbd0 ffc555 ff732c da2644',
    }.items():out+=grad(name,colors.split())
    return out


def root_svg(w,h,defs,body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" width="{w}" height="{h}" '
            f'viewBox="0 0 {w} {h}" stroke-linejoin="round" stroke-linecap="round">\n'
            f'<defs>{defs}</defs>\n{body}</svg>\n')
