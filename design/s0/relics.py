"""Layered, original cut-paper motifs for the card and battlefield studies."""
from ink import *


def tower():
    out=grad('roof','6496a5 28465e 122538 172032'.split(),'d')
    out+=grad('masonry','454059 645762 28273c 101628'.split(),'h')
    out+=grad('lit','fff9be fbb854 a34026'.split())
    out+=grad('cloth','873236 d25940 5c192b'.split(),'h')
    out+=path('M97 10Q69 -2 64 14T30 22L45 29 35 37Q51 37 68 24T97 27Z','@cloth',INK,2)
    out+=path('M94 13Q78 8 65 18T36 24M62 24l-6 3','#00000000','#ffb64e',1.8)
    out+=path('M98 34L96 9','none','#0a1223',6)+line(96,10,98,41,'#eeac61',2)+diamond(96,6,3,'@metal',INK)
    out+=path('M72 103L60 168 48 174 45 190Q92 202 154 190L150 174 139 166 129 101Z','@masonry',INK,5)
    for j in range(5):
        y=114+j*12
        out+=path(f'M{70-j*2} {y}Q98 {y+8} {131+j*2} {y-1}m-18 4l1 11m{-31+j%2*10} -13l-2 12','none','#0a1424',1.4,.84)
    out+=path('M60 171L74 109 82 115 78 173M129 109L142 170 127 174 120 114','@steel',INK,2)
    out+=path('M78 181L80 141Q84 128 99 123Q116 129 119 141L122 181Z','#10101e','#c08852',3)
    out+=path('M86 178L87 146Q90 135 99 131Q108 136 112 146L113 178Z','@lit')
    out+=path('M99 132V180M88 147L109 146M89 169L112 167','none','#893e32',2.5)
    out+=path('M41 179L55 170 95 177 149 170 159 180 159 192 99 198 41 192Z','@masonry',INK,4)
    out+=path('M42 180L96 186 158 180M54 171L96 177 147 170','none','#daa669',2)
    out+=path('M54 74L93 62 146 73 141 112 102 127 57 113Z','@masonry',INK,5)
    out+=path('M57 76L98 67 145 76 139 101 100 109 62 102Z','@lit',INK,3)
    for x in [61,78,99,121,139]:
        out+=path(f'M{x-3} 74l1 29 4 1 3-28Z','#14172a','#643a2b',1.3)
        out+=line(x-1,78,x,101,'#98673d',1)
    out+=path('M45 97L99 106 154 97 147 110 99 121 51 111Z','#30263a',INK,4)+path('M46 98L99 108 153 98M53 109L99 118 145 109','none','#d09453',2.7)
    out+=path('M64 110l4 19 8 -15M124 115l8 14 4 -19M94 115l5 11 7-12','#9b6738',INK,2)
    out+=path('M97 19C87 46 66 62 35 67Q50 82 100 83Q151 82 166 66C133 67 108 42 97 19Z','@roof',INK,4)
    out+=path('M97 22Q78 61 36 67Q74 66 97 46L100 78 123 75Z','#578a98')
    out+=path('M60 66Q86 53 97 24L80 77Q98 52 97 24L126 75Q130 74 142 71L105 39 102 38Z','#20384d')
    out+=path('M96 23Q78 59 39 67M96 28L80 76M101 25Q106 55 125 75','none','#a6c7bf',2)
    out+=path('M34 65Q94 79 167 64L153 76Q92 91 48 76Z','#131325',INK,2)
    out+=path('M33 64Q99 81 167 63M46 75Q99 91 153 75','none','@metal',3.1)
    out+=path('M89 39l8-21 10 20 -8 -5Z','@metal',INK,1.6)
    out+=diamond(100,75,11,'#172b39','#ebb874',2.2)+diamond(100,75,5,'@lit')
    for x in [47,152]:
        out+=path(f'M{x} 75l0 10','none','#f8c869',1.7)
        out+=diamond(x,89,5,'@lit',INK,1.8)+glow(x,89,15,16,'warm',.5)
    return out+glow(97,95,52,24,'warm',.27)


def spider():
    out=grad('shell','aeefd2 469e8e 224560 161e35'.split(),'d')
    out+=grad('under','376878 16243b 101623'.split())
    out+=grad('sting','fff6c7 e1b673 ab5d36'.split())
    # Eight separately articulated, folded legs.
    side=''
    for i,(bx,by,kx,ky,tip,ty) in enumerate([(71,105,44,14,12,82),(66,114,21,51,4,123),
                                                (68,126,14,100,15,166),(80,138,39,134,49,192)]):
        side+=path(f'M{bx+5} {by+12}L{kx} {ky+17}Q{tip-4} {ty-14} {tip} {ty}L{tip-4} {ty-5}Q{tip-5} {ky+25} {kx-5} {ky}L{kx+1} {ky-5}L{bx+12} {by-8}Z','@under','#080d1e',4)
        side+=path(f'M{tip} {ty-6}Q{tip-1} {ky+24} {kx-4} {ky+5}L{kx} {ky}L{kx+4} {ky+14}Z','@shell')
        side+=path(f'M{kx} {ky+2}L{bx+7} {by-8}L{bx-6} {by+2}Z','@shell')
        side+=path(f'M{kx-4} {ky+3}L{kx} {ky-4}L{bx+4} {by-6}','none','#aff1d1',2,.9)
        side+=diamond(kx,ky+8,6,'@sting',INK,2)
        side+=line(kx-5,ky+14,kx+4,ky+17,'#f0d493',2)
    out+=side+group(side,200,0,-1,ky=1)
    out+=path('M60 98Q40 47 74 22L100 9 126 22Q160 47 140 98L100 136Z','@shell',INK,5)
    out+=path('M100 15L111 29 138 40 130 63 112 78 100 103 88 78 70 63 62 40 89 29Z','#132840',INK,2)
    out+=path('M100 18L106 42 130 42 112 54 100 82 88 54 70 42 94 42Z','@sting')
    out+=path('M66 43Q60 63 74 83L80 66M134 43Q140 63 126 83L120 66','#63ccac')
    out+=diamond(100,51,9,'#13324a')+diamond(100,49,5,'@jade')
    out+=path('M100 76Q76 68 54 87L44 70Q34 92 50 120L58 147 84 157 100 172 116 157 142 147 150 120Q166 92 156 70L146 87Q124 68 100 76Z','@under',INK,5)
    out+=path('M50 88Q87 91 100 79Q121 91 150 88L135 118 100 142 65 118Z','#0a1529')
    halves=path('M45 80Q68 95 96 81L100 99 91 119 87 105 65 96 58 119Z','@shell',INK,2.1)
    halves+=path('M49 90L62 96 88 101M53 114L56 131 74 144','none','#9ff4cc',2.6)
    halves+=path('M64 103L88 113 86 124Q65 127 64 103Z','#abffae','#0c1927',2)
    halves+=glow(78,115,23,19,'sea',.65)+line(74,111,77,120,'#faffcb',2.6)
    halves+=circ(58,106,3,'#aaffbd')+circ(65,131,3,'#aaffbd')
    halves+=path('M73 133L90 139 91 154 86 179Q68 156 73 133Z','@sting',INK,3)
    halves+=path('M76 137L79 153 84 159','none','#fff0c2',2)
    out+=halves+group(halves,200,0,-1,ky=1)
    return out+diamond(100,89,8,'@sting',INK,2)+diamond(100,89,4,'#56ffd1')


def web(radius=80,n=8):
    out=''
    for i in range(n):
        a=2*i*pi/n
        out+=line(0,0,radius*cos(a),radius*sin(a),'#bcfaff',2)
        out+=circ(radius*cos(a),radius*sin(a),3,'#eaffff')
        for j in [0.38,.66,.93]:
            r=radius*j
            b=a+2*pi/n
            out+=path(f'M{f(r*cos(a))} {f(r*sin(a))}Q{f(.67*r*cos((a+b)/2))} {f(.67*r*sin((a+b)/2))} {f(r*cos(b))} {f(r*sin(b))}','none','#aff1ff',2.7,.97)
    return out


def webbing():
    out=glow(100,125,91,86,'aqua',.9)
    out+=path('M34 83Q105 145 164 88L132 163 96 188 67 157Z','#0a325c','#2c6674',1,.91)
    out+=group(web(),100,124,.77,22)
    out+=path('M41 80Q100 103 158 80M53 160Q101 176 146 153','none','#192546',9)
    for y in [81,156]:
        out+=path(f'M{44 if y==81 else 50} {y}Q98 {y+28} {156 if y==81 else 150} {y}','none',ICE,2,1,'stroke-dasharray="5 4"')
        for x in range(60,150,10):
            yy=y+13-((x-100)/13)**2
            out+=line(x-2,yy-5,x+2,yy+5,'#d7ffff',2.4)
    out+=diamond(100,125,17,'#0a2440','#e3ffff',2.6)+diamond(100,125,10,'@spirit')
    out+=glow(100,125,34,36,'snow',.7)+star(100,125,11,'#ffffff')
    for x,y in [(41,72),(156,82),(48,155),(161,135),(121,35),(30,110)]:
        out+=glow(x,y,25,25,'aqua',.8)+star(x,y,7,ICE)
    return out


def flame():
    out=glow(98,105,121,115,'coal',.9)
    out+=path('M90 190Q18 181 25 103L44 123Q29 75 76 43L71 79Q111 51 94 3Q156 43 142 101L169 72Q193 185 90 190Z','@flame','#a63c23',2)
    out+=path('M77 175Q37 155 51 105L60 131Q65 97 107 77L114 38Q142 80 122 113L157 99Q157 169 110 178Z','#ffe280')
    out+=path('M113 177Q55 164 91 115L96 134Q120 113 112 89Q150 138 113 177Z','#fff7cc')
    for i,(x,y) in enumerate([(27,83),(51,58),(125,14),(158,61),(173,37),(67,31),(47,23)]):
        out+=diamond(x,y,3+(i%3),'#ffdc8c',ratio=2)
    return out


def spell(kind):
    if kind=='heal':
        out=glow(100,108,98,97,'sea',1)
        out+=group(use('fire'),23,6,.78)
        leaf=path('M97 181Q12 163 14 86Q26 111 53 115L32 81Q78 117 97 181Z','@jade',INK,4)
        leaf+=path('M80 163L39 129Q81 143 83 144','none','#c8f8b8',3)
        out+=leaf+group(leaf,200,0,-1,ky=1)
        return out+star(103,112,41,'#ffffff')+star(49,68,13,'#fffbb4')
    if kind=='chain':
        out=glow(110,92,118,111,'warm',.8)
        coords='M129 8L37 107 92 100 66 185 167 68 110 78Z'
        out+=path(coords,'@flame','#983019',11)+path(coords,'none','#fffacb',5)
        out+=path('M40 39L54 57 17 91 23 73 6 74M189 115L182 135 134 181 156 139 145 142Z','#ffd16b')
        for i in range(10):
            out+=group(path('M-7 -66L0 -91 3 -80 13 -95','none','#ffd457',3),100,99,.94,i*36)
        return out
    out=glow(100,105,109,119,'coal')
    # A falling fireball with a ring of shattered stone and light.
    out+=path('M36 54L85 102 42 14Q83 43 97 61L91 7 143 69 154 45Q181 116 127 146L83 135Z','@flame')
    out+=path('M113 140L20 62Q63 85 83 90L76 62 126 114 134 91 147 151Z','#fff6c1')
    out+=path('M81 103L105 94 141 115 137 143 113 163 81 146 69 121Z','#421e30','#ffad48',4)
    out+=path('M109 97L90 123 105 154 70 124 82 106M110 125L137 113 128 102Z','#f88535')
    out+=path('M17 163Q-10 128 61 130Q-15 150 101 158Q194 159 166 128Q244 166 102 174Q38 176 17 163Z','#fff1b0')
    out+=path('M45 173L28 196 76 177M120 175L157 197 146 177M92 177L86 201 104 180M41 157L16 116 66 152M136 161L195 99 168 151Z','#ffad4c')
    for x,y in [(32,100),(151,35),(55,63),(184,88),(62,178),(11,106)]:
        out+=diamond(x,y,4,'#ffe899')
    return out+glow(107,160,90,20,'warm',.6)


def other(kind):
    if kind=='priest':
        out=path('M37 182Q68 132 63 111Q29 106 40 70L90 6 139 56 152 103 124 120 159 189Z','@jade',INK,4)
        out+=path('M48 103Q53 53 92 35Q130 56 133 100L94 123Z','#0e2633','#ffda89',5)
        out+=path('M48 134L86 182 97 143 113 164 132 118Q162 137 173 186L34 196Z','#186663',INK,3)
        out+=path('M60 113L94 163 123 113 93 131Z','#ffe0a0')
        out+=path('M61 89L82 91Q76 106 61 89M125 89L102 91Q110 106 125 89','#aeffbe')
        out+=line(162,75,150,192,'#b78248',7)
        return out+glow(160,61,66,76,'sea')+diamond(161,62,21,'@jade','#ffdf8d',4)+star(161,60,32,'#fff6bf')+star(92,54,19,'#fff1bd')
    if kind=='bell':
        out=use('tower')
        out+=path('M64 140Q73 129 71 106Q69 82 100 81Q128 82 128 110Q127 128 142 140Z','@metal',INK,3)
        return out+circ(100,145,9,'@metal',INK,2)
    if kind=='frost':
        out=path('M39 96L87 125 113 125 161 96 113 158 140 190 60 190 87 159Z','@steel',INK,4)
        out+=glow(100,74,95,93,'haze')+diamond(100,75,44,'#3957bd','#edfaff',5,1.48)
        out+=path('M100 12L80 82 100 140 111 72Z','#e2f1ff')+path('M100 13L112 71 144 76Z','#839cef')
        return out+star(49,60,15)+star(150,35,10)
    raise ValueError(kind)


def illustrated_defs():
    pieces={'tower':tower(),'spider':spider(),'silk':webbing(),'fire':flame(),
            'tower_silk':use('tower')+use('silk'),
            'spider_tower':use('spider',0,27,1,ky=.87)+use('tower',55,-2,.44)+glow(101,77,55,23,'snow',.8)+
            path('M58 74Q99 100 142 74','none',ICE,6,1,'stroke-dasharray="2 6"')}
    for key in ['pulse','chain','heal']:pieces[key]=spell(key)
    for key in ['priest','bell','frost']:pieces[key]=other(key)
    pieces['bell_silk']=use('bell')+use('silk')
    for key in ['king','wolf','warden']:
        pieces[key]=inline_svg(key)
    return ''.join(define(n,a) for n,a in pieces.items())
