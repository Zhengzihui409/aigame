"""The embergate, stone bridge and fifth-night combat study."""
from loom import *


def fort_defs():
    z=grad('gate',['100e22','392331','352738','181829','442735','24182a'],'h')
    z+=grad('hearth',['ffde79','d0612e','5b2731','1a1624'])
    z+=grad('iron',['151728','51424c','313244','282538','191829'],'h')
    z+=grad('ashlar',['858795','56586b','272539','1b1b2c'])
    z+=grad('road',['9c8691','736777','55465a','312e42'])
    z+=grad('herald',['224442','124449','10313a','091825'])
    z+=grad('clouds',['060b22/.72','0a1323/0'])
    z+=grad('dusk',['0d1729/0','0b1224/.54','0b0d18/.95'])
    z+=grad('alarm',['380f25','5e1f2b','351320'],'h')
    z+=grad('strip',['c53743','f55c4e','ffae67'],'h')
    return z


def arcade(x,y,w,h,paint,outline,edge=2):
    return path(f'M{x-w/2} {y}v{-h+w*.63}q0 {-w*.38} {w/2} {-w*.63}q{w/2} {w*.25} {w/2} {w*.63}V{y}Z',
                paint,outline,edge)


def main_gate():
    r=Random(83)
    out=glow(0,220,214,211,'coal',.45)+glow(0,230,167,139,'gold',.42)
    for radius in [76,81]:
        out+=circ(0,215,radius,'none','#ffdaad',1.6,.8)
    for i in range(-9,10):
        out+=group(line(0,-85,0,-91-(i%4==0)*10,'#fff2ba',1.6,.81),0,215,1,10*i)
    # Narrow, crooked gables behind the altar.
    left=path('M-118 428V308L-95 278V250L-85 235 -82 172 -66 115 -56 188 -56 257 -37 280 -41 427Z','@iron','#0c0e1c',4)
    left+=path('M-96 234Q-78 192 -66 113Q-60 196 -42 234L-70 248Z','@roof','#111426',4)
    left+=path('M-95 229L-69 239 -47 232 M-65 133L-69 234M-64 168L-58 221','none','#ac7455',2)
    left+=path('M-67 138V101','none','#332030',4)+diamond(-67,104,4,'@metal',INK,1)
    left+=path('M-68 103Q-92 90 -103 105T-131 99Q-124 115 -113 115L-126 121Q-111 129 -94 115Q-79 102 -68 118Z','@cloth','#38192a',1.4)
    left+=path('M-72 107Q-91 98 -103 111L-113 116','none','#e07d48',1.5)
    left+=arcade(-69,288,11,35,'@lit','#151120',2)+glow(-69,271,20,34,'warm',.46)
    left+=path('M-95 310L-95 238 -83 251 -82 309ZM-92 294L-74 300 -64 293 -61 313 -80 329Z','@steel',INK,2)
    left+=path('M-139 420V337L-94 296 0 333V425Z','@gate','#151421',3)
    for x in [-113,-92,-71]:
        left+=arcade(x,401,12,58,'@hearth','#170f19',3)+line(x,350,x,399,'#5d2630',2)
    for side in [1,-1]:
        out+=group(left,0,0,side,ky=1)
    out+=path('M-86 426L-77 292 -54 283 -54 268H55V283L77 292 86 426Z','@gate',INK,4)
    out+=arcade(0,428,119,152,'@iron','#986341',4)
    out+=arcade(0,428,96,132,'@gate','#261326',4)
    out+=arcade(0,428,77,120,'@hearth','#d5864b',4)
    out+=arcade(0,428,62,103,'@lit','#291221',4)
    for i in [-2,-1,0,1,2]:
        out+=line(i*12,330+abs(i)*9,i*12,427,'#53222c',4)
    out+=path('M-35 380H35M-35 404H35','none','#763332',4)
    for side in [-1,1]:
        z=path('M46 426L51 329 42 309 65 319 75 422Z','@iron','#120f1f',3)
        z+=path('M43 426V406H76L80 425M45 330L70 336 68 320 47 316Z','@metal',INK,2)
        z+=path('M56 398L56 343 63 345 65 396Z','@hearth')
        z+=path('M27 308L63 273 103 254 76 294 44 309Z','@roof',INK,3)
        z+=path('M36 306Q80 284 102 256','none','#f7b667',2)
        out+=group(z,0,0,side,ky=1)
    out+=glow(0,384,74,75,'coal',.56)
    # The brazier and a continuous flame are readable between both spires.
    out+=glow(0,236,177,175,'warm',.77)+glow(0,228,142,143,'coal')
    out+=group(use('fire'),-65,128,.65,ky=.76)
    out+=path('M-71 230Q-46 258 0 255Q49 257 71 230L51 281 0 318 -52 281Z','@iron','#171225',4)
    out+=path('M-64 244Q-2 287 65 243L57 257Q13 300 -58 257Z','@metal',INK,1.6)
    out+=path('M-51 268L-2 288 50 268 0 305Z','@hearth')
    out+=path('M-65 236Q0 275 65 236','none','#ffdf92',3.2)
    out+=diamond(0,281,19,'#4a2529','#fac275',3,1.85)+diamond(0,281,11,'@flame','#edac60',2,1.8)
    out+=glow(0,280,36,39,'warm',.66)+star(0,279,12,'#fff5bb')
    for _ in range(39):
        x,y=r.uniform(-49,51),r.uniform(96,253)
        out+=group(diamond(0,0,r.uniform(.5,2.5),'#fff5bb',ratio=2),x,y,1,r.randrange(32))
    return out


def bridge(w):
    r=Random(164)
    z=box(0,423,w,99,'@road')
    for x in range(-30,w+90,56):
        z+=path(f'M{x} 426v-14l46 -1 1 13Z','@ashlar',INK,2)
        z+=line(x+2,413,x+43,412,'#a8a6ab',1.5)
    z+=line(0,425,w,425,'#160f23',4)
    for y in [429,444,463]:
        x=-r.randint(0,54)
        while x<w:
            dx=r.randint(48,117)
            shift=int((x-w//2)*.036)
            z+=points([(x,y),(x+dx-2,y),(x+dx+shift-3,y+14),(x+shift,y+14)],r.choice(['#372b3b','#665064','#64566a','#635169']),o=.58)
            z+=line(x,y,x+shift,y+14,'#211e31',1.4,.75)
            z+=line(x+4,y+1,x+dx-3,y+1,'#b6a1a2',1,.7)
            for i in range(6):
                a=x+r.randint(8,dx-8)
                z+=line(a,y+3+i*2,a+r.randrange(1,11),y+3+i*2,r.choice(['#b39ba7','#110f21']),.8,.54)
            x+=dx
    z+=glow(w/2,437,192,52,'warm',.45)+glow(w/2,426,87,28,'coal',.6)
    for side in [-1,1]:
        for j in range(3):
            z+=line(w/2+side*(33+j*5),432+j*9,w/2+side*(90+j*8),432+j*9,'#ffc793',1.1,.49)
    z+=box(0,469,w,54,'@ashlar')
    for x in range(0,w,74):
        z+=line(x,470,x,494,'#14152b',2)
    z+=line(0,469,w,469,'#292137',4)+line(0,471,w,471,'#c6b5b0',1.5)
    z+=box(0,447,w,47,'@dusk')
    return z


def garrison_flag(x,y,east,foes):
    a=path('M-56 4H56V69L0 87 -56 69Z','@herald',INK,3)
    a+=path('M-56 4H56V69L0 87 -56 69Z','@warp',o=.18)
    a+=stitch('M-51 6V66L0 81 51 66V6','#b6b090',1,.75,'4 4')
    a+=line(-67,4,67,4,'#221622',7)+line(-67,3,67,3,'#cbbb91',2)
    for side in [-1,1]:a+=stud(side*64,4,4)
    a+=txt(-17,32,'东门' if east else '西门',20,IVORY,True)
    a+=circ(27,24,14,'#742232','#fb8876',1.8)+txt(27,31,foes,19,'#ffe5c8')
    a+=group(tag_icon('keep'),-33,54,.96)
    for i in [-17,-4,32]: a+=diamond(i,53,5.1,'#a3f3ba','#205b4e',1)
    a+=group(tag_icon('ally'),15,53,.98)
    return group(a,x,y)


def side_hud(w,wide):
    c=w//2
    z=box(0,0,w,117,'@clouds')
    # Castle status, day dial and stitched background controls.
    a=ribbon(35,19,226,62,'@felt','#93765a')
    a+=txt(90,46,'城火',21,IVORY,True,'start')+txt(242,46,'100 / 100',19,'#ffe1a3',False,'end')
    a+=box(90,55,150,10,'#211423',3,'#070e1c',3)+box(90,55,150,10,'@flame',3)
    a+=circ(51,49,36,'#0c1524','#b18756',2)+circ(51,49,31,'#32202a','#866240',1)+use('fire',21,17,.31)
    z+=a
    z+=group(path('M-190 -4H190L179 33 158 52 96 52 61 80 -61 80 -96 52 -158 52 -179 33Z','@felt','#b69061',2)+
             stitch('M-183 0L-174 31 -154 47H-94L-59 74H59L94 47H154L174 31 183 0','#ab9577',1,.76)+
             txt(0,36,'第五夜   ·   第三波',24,IVORY,True,space=1)+txt(0,65,'01:11',20,SILVER)+
             group(tag_icon('ally'),-145,26,1.1)+txt(-117,34,43 if wide else 44,19,IVORY)+
             circ(117,26,10,'#bf8143','#ffca7b',1.9)+diamond(117,26,4,'#60302a')+txt(144,34,18 if wide else 8,19,IVORY),c)
    z+=group(curl(0,0,.48,'#cfb079'),c-232,58)+group(curl(0,0,.48,'#cfb079'),c+232,58,-1,ky=1)
    for i,key in enumerate(['rate','pause','sound']):
        x=w-192+68*i
        z+=ribbon(x-28,18,56,56,'@felt','#968970')
        if key=='rate':z+=txt(x,54,'1×',23,IVORY)
        elif key=='pause':
            for dx in [-10,3]:z+=box(x+dx,35,7,22,IVORY,1)
        else:
            z+=group(path('M-14 -5H-9L0 -13V13L-9 5H-14Z',IVORY)+path('M5 -6Q11 0 5 6M10 -10Q20 0 10 10','none',IVORY,2.3),x,46)
    # Skull notches and warning icon remain distinct without color.
    x=w-362
    a=path('M0 8L22 12 36 0H319L333 12H348L341 28V109L329 120H27L16 108V37Z','@alarm','#ff8773',1.8)
    a+=stitch('M30 114H327L335 106M35 7H316','#edafa5',1,.5)
    a+=path('M16 8L7 -9 26 1 36 -12 44 1 62 -7 55 9Z','#dd5942','#ffc49b',1.5)
    a+=txt(51,35,'东门',19,'#ffc3a2',True)+txt(87,34,'无冕骨王',23,'#fff0df',True,'start')
    a+=txt(323,33,'358 / 370' if wide else '338 / 370',19,'#ffe3d4',False,'end')
    a+=box(35,45,287,11,'#130c1c',3)+box(35,45,278 if wide else 263,11,'@strip',3)
    a+=path('M38 80L49 62 60 80Z','#ffcc97')+txt(49,80,'!',18,'#411526')
    a+=txt(69,81,'蓄力 4 秒',19,'#ffdfad',True,'start')+txt(321,81,'同侧打断',18,'#fff3d1',False,'end')
    a+=txt(178,106,'震荡、缚影、临时援军或 48 伤害',18,'#ffddd0')
    return z+group(a,x,94)


def spirit_motes(x,y,n=21):
    r=Random(n+3)
    a=''
    for j in range(n):
        xx,yy=r.uniform(-82,83),r.uniform(-60,38)
        a+=line(xx,yy,xx-2,yy+3,'#ffd48a',r.uniform(.9,2))
    return group(a,x,y)


def watchtower(x,y,kind,size=156,dual=False):
    scale=size/200
    z=oval(x,y,55,12,INK,o=.65)
    z+=use(kind,x-size/2,y-size,scale)
    if dual:
        z+=glow(x,y-94,89,92,'aqua',.58)
        z+=path(f'M{x-55} {y-65}l8 17 23 6 4 -20Z','@steel',INK,2)
        z+=use('tower',x-64,y-117,.27)
        z+=stitch(f'M{x-54} {y-63}l34 2',ICE,4,1,'1 5')
        z+=path(f'M{x-52} {y-60}q54 16 100 -8','none','#5cb7ff',5,.62)
        z+=stitch(f'M{x-52} {y-60}q54 16 100 -8','#dffeff',3)
    for j in [-1,0,1]:
        z+=box(x+j*14-6,y-size-4,12,5,'#ffe4a7',1,INK,1.4)
    return z


def wolf(x,y,flip):
    z=oval(x,y,67,10,INK,o=.67)+glow(x,y-53,120,91,'red',.84)
    z+=group(use('wolf',-78,-116,.78,ky=.58),x,y,-1 if flip else 1,ky=1)
    z+=glow(x,y-32,52,47,'aqua',.22)
    z+=group(web(),x-9,y-26,.374,13,.86)
    return z


def front(w):
    c=w//2
    wide=w>1400
    o=1 if not wide else 1.2
    z=watchtower(c-145*o,427,'bell_silk' if wide else 'tower_silk',178,True)
    z+=watchtower(c-239*o,428,'tower' if wide else 'frost',149)
    z+=watchtower(c+148*o,429,'tower',175)
    z+=watchtower(c+242*o,427,'tower',149)
    if wide:z+=group(use('silk'),c-237*o-75,280,.75)
    z+=garrison_flag(c-288*o,141,False,2 if wide else 1)+garrison_flag(c+(271*o if wide else 206),141,True,2)
    for side in [-1,1]:
        x=c+side*(301 if wide or side<0 else 277)*o
        z+=oval(x,456,52,10,'#0b1020',o=.57)+glow(x,378,94,101,'sea',.29)
        z+=group(use('warden',-75,-150,.75),x,463,side,ky=1)
    # Small slivers of light on the shot path, kept below the telegraph.
    near=113 if wide else 110
    z+=wolf(near,461,False)
    if wide:z+=wolf(275,458,False)
    for bx in ([near,275] if wide else [near]):
        z+=box(bx-30,336,60,6,'#291229',2,INK,2)+box(bx-30,336,33,6,'#ff6962',2)
    dst=329 if wide else 226
    z+=path(f'M{c-132*o} 304 Q{c-292*o} 233 {dst} 324','none','#f9c766',1.65,.73)
    z+=star(dst,324,6,'#ffe69d')
    bossX=w-115
    z+=glow(bossX,344,165,159,'red',.95)+glow(bossX,340,119,116,'red',.89)
    z+=oval(bossX,453,93,12,'#0c0b1f',o=.75)
    z+=use('king',bossX-113,225,1.13)
    z+=group(web(),bossX+21,417,.51,9,.9)
    z+=wolf(w-(270 if wide else 227),468,True)
    z+=glow(bossX-92,296,57,60,'red',.72)+star(bossX-92,296,13,'#ffd8ba')
    return z


def deck(x,y):
    z=group(box(-24,-32,48,64,'#1d2732',6,'#a28b69',2),x-5,y-6,1,-10)
    z+=group(box(-24,-32,48,64,'#172337',6,'#c69d64',2)+box(-19,-27,38,54,'@warp',3,'#6d665d')+
             diamond(0,0,14,'#24394a','#d6ad77',1.5)+needle_mark(0,0,.34),x+2,y,1,4)
    return z+txt(x,y+60,'牌堆',18,IVORY,True)


def hand(w):
    c=w//2
    s=box(0,481,w,239,'@tray')+box(0,482,w,240,'@warp',o=.17)
    s+=line(0,482,w,482,'#736048',2)+stitch(f'M0 488H{w}','#978068',1,.77)
    s+=glow(c,514,317,40,'sea',.21)
    s+=txt(c-164,523,'灵力',19,'#d1efde',True)
    for i in range(8):
        x=c+(i-3.5)*31
        s+=glow(x,516,24,20,'sea',.62)+diamond(x,514,11,'@jade','#c7ffef',1.1,1.19)
        s+=path(f'M{x} 504l-7 10 7 -3 6 3Z','#f4ffdf')
    s+=txt(c+158,522,'8 / 8',20,'#d1efde')
    for d in [1,-1]:
        s+=sep(c+291*d,514,135,'#918776')
    s+=deck(44,607)
    s+=group(box(-15,-22,30,41,'#283948',4,'#b6a98e',2),w-48,601,1,-18)
    s+=group(box(-15,-22,30,41,'#182335',4,'#cdba98',2)+diamond(0,0,8,'@metal'),w-41,601,1,12)
    s+=txt(w-44,648,'8 / 8',18,IVORY)
    step=138+(w-1280)*.072
    for i,key in enumerate(['heal','warden','warden','priest','pulse','pulse','pulse','chain']):
        tilt=(i-3.5)/3.5
        s+=face(key,c+(i-3.5)*step,618+7*tilt**2,1,tilt*2.9)
    return s


def fight(w):
    c=w//2
    sky=group(inline_svg('valley'),c-800,0)
    z=layer('月下雾谷',sky)
    z+=layer('守城石桥',bridge(w))
    z+=layer('城火',group(main_gate(),c,0)+spirit_motes(c,197))
    z+=layer('驻军与来袭',front(w))
    z+=layer('夜次、城火与东门预警',side_hud(w,w>1400))
    z+=layer('手牌与灵力',hand(w))
    return z+layer('纸面肌理',box(0,0,w,720,'@etch',o=.102))
