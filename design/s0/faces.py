"""The reusable 132 × 172 card and stitched fabric components."""
from ink import *
from relics import illustrated_defs, web

THEMES={'keep':('d8a762','e5d4a3','a46d3a','39424f','a36a44'),
        'ally':('56c6a7','bfe9bf','307e79','213d4d','689681'),
        'spell':('f48246','ffd49b','ac4637','411f32','ac4935'),
        'soul':('8dddfb','e3ffff','388bce','152745','346498')}
CARDS={'tower':('箭塔','keep'),'spider':('蜘蛛','ally'),'warden':('守卫','ally'),
       'pulse':('震荡','spell'),'heal':('愈火','spell'),'chain':('连锁','spell'),
       'priest':('愈师','ally'),'tower_silk':('蛛网箭塔','soul'),'spider_tower':('移动蜘蛛','soul'),
       'bell':('送葬钟楼','keep'),'bell_silk':('蛛网钟楼','soul'),'frost':('霜灯','keep')}


def stud(x,y,r,edge='#d1ac70',fill='#49362d'):
    return circ(x,y,r+1,INK)+circ(x,y,r,fill,edge,.9)+circ(x-.3*r,y-.3*r,r*.33,edge)


def needle(length=88):
    return (path(f'M0 -3.3Q-9 0 0 3.3L{length-15} 1.2L{length} 0L{length-15} -1.2Z','@steel','#1f2232',.9)
            +path(f'M0 -2.5L{length} 0 -1 1Z','#e3f6f6')+oval(4,0,5,1.25,'#182134'))


def stitch(d,tone=ICE,sw=1.4,alpha=1,dash='4 4'):
    return path(d,'none',tone,sw,alpha,f'stroke-dasharray="{dash}"')


def ribbon(x,y,w,h,tone='@felt',edge='#807565',sewn=True):
    cut=9
    s=path(angular('',0,3,w,h,cut),INK,'#090b13',3)
    s+=path(angular('',0,0,w,h,cut),tone,edge,1.5)
    if tone.startswith('@'):
        s+=path(angular('',0,0,w,h,cut),'@warp',o=.12)
    if sewn:s+=stitch(angular('',4,4,w-8,h-8,7),edge,1,.81,'3 4')
    return group(s,x,y)


def sep(x,y,width,c='#c5ad86',dark=False):
    z=diamond(x,y,3,c)
    for side in [1,-1]:
        z+=line(x+side*8,y,x+side*width/2,y,c,1,.4)
        z+=points([(x+side*6,y),(x+side*12,y-1.3),(x+side*width*.3,y),(x+side*12,y+1.3)],c)
    return z


def gem(x,y,n,dark=False,k=1,size=20):
    shield=n==2
    rim='#facb79' if not dark else '#c65e5b'
    fill=('@jade' if shield else '@flame') if not dark else '#4c303a'
    d='M0 -16L16 -11 15 4Q13 12 0 18Q-13 12 -15 4L-16 -11Z' if shield else 'M0 -18L17 0L0 18 -17 0Z'
    a=path(d,'#0b1224','#060912',5)+path(d,fill,rim,1.65)
    a+=group(path(d,'#133337' if shield else '#732e23','#ffe5af',.9,.9),0,0,.77)
    a+=path('M-11 -8L-1 -13 10 -8 3 -9Z' if shield else 'M-12 -1L0 -15 12 -1 0 -10Z','#ffeacd',o=.73)
    a+=txt(0,8,n,size,'#fff9da' if not dark else '#ffaca1',False,shadow=1)
    if dark:a+=line(-13,9,9,-13,'#ff7269',2.1)
    return group(a,x,y,k)


def tag_icon(kind):
    if kind=='keep':
        return path('M-9 -6V-11H-6V-7H-2V-11H2V-7H6V-11H9V-5L6-2 7 7H2V2Q0-2 -2 2V7H-7L-6-2Z','#f7db9f')
    if kind=='ally':
        return (path('M-8 1Q-10 -9 0 -9T8 1L5 4 4 8H-4L-5 4Z','#bdf7d7')+
                path('M-6 -2L-1 0Q-5 5 -6 -2M6 -2L1 0Q5 5 6 -2','#122136')+diamond(0,4,1,INK))
    if kind=='spell':
        return path('M-3 9Q-13 4 -6 -5L-4 0Q2 -5 -1 -10Q9 -5 7 1L10 -2Q10 8 1 9L2 5 -2 0Z','#ffbc85')
    return group(needle(20),-7,6,1,-44)+path('M-8 -5Q8 5 -5 9','none',ICE,1.8)


def card_defs():
    s=''
    for tag,(t,hi,lo,dark,lite) in THEMES.items():
        s+=grad(tag+'Rim',[hi,t,lo,dark,lo,t],'d')
        s+=grad(tag+'Sky',['0a1222',dark,lite,'151729'])
        s+=grad(tag+'Light',[hi+'/.85',t+'/.4',t+'/0'],'r')
    s+=grad('banner',['070f20','292636','141829','070c15'],'h')
    s+='<clipPath id="art-frame">'+path('M10 134L10 34Q10 14 66 9Q122 14 122 34V134Z',INK)+'</clipPath>'
    s+=define('backstitch',stitch('M0 0H25','#f4dab1',1,1,'2 3'))
    s+=illustrated_defs()
    for key in CARDS:s+=define('face-'+key,build_face(key))
    for key in ['frost','spider','tower','warden','pulse','bell']:
        s+=define('small-'+key,build_face(key,True))
    return s


def card_scene(key):
    tag=CARDS[key][1]
    c='#'+THEMES[tag][0]
    r=Random(212)
    s=box(6,7,120,135,'@'+tag+'Sky')
    s+=glow(73,75,70,73,tag+'Light')
    if tag in ['keep','ally','soul']:
        s+=circ(86,49,25,'#fff2c4',o=.33 if tag!='soul' else .23)
        for i in range(2):
            s+=points([(0,141)]+[(x,r.randint(68,98)+16*i) for x in range(0,140,14)]+[(135,141)],'#14213a',o=.4+.22*i)
        for x in [11,19,26,35,106,113,122]:
            h=r.randint(22,54)
            s+=group(path('M0 0L-7 24 -4 22 -12 34 -7 32 -14 41 -10 40 -17 49H17L10 40 14 41 7 32 12 34 4 22 7 24Z',INK),x,123-h,h/50)
    else:
        for i in range(21):
            s+=group(points([(0,0),(r.randint(-8,-1),-77),(2,-65)],FIRE,o=.23),70,83,1,i*17)
    for i in range(36):
        s+=circ(r.randint(10,120),r.randint(16,124),r.choice([.4,.7,1.2]),'#ffffef',o=r.uniform(.26,.92))
    for i in range(5):
        s+=star(r.randint(32,110),r.randint(24,100),r.randint(2,6),IVORY,.85)
    if key=='warden':
        s+=use(key,5,8,.67)
    elif key in ['spider','spider_tower']:
        s+=use(key,16,23,.54)
    elif key in ['heal','priest','chain','pulse']:
        s+=use(key,18,20,.55)
    else:
        s+=use(key,14,15,.57)
    s+=box(10,10,116,121,'@etch',o=.14)
    if tag=='soul':
        s+=glow(71,88,84,50,'aqua',.21)
        s+=path('M7 104Q25 115 44 92M91 97Q115 75 123 53','none','#236899',5)
        s+=stitch('M7 104Q25 115 44 92M91 97Q115 75 123 53','#caffff',1.65)
    return crop('art-frame',s)


def build_face(key,small=False,*,art_only=False):
    name,tag=CARDS[key]
    t,hi,lo,dark,_=['#'+u for u in THEMES[tag]]
    out=box(1,5,130,168,'#070714',13,'#040714',2)
    out+=box(1,1,130,168,'@'+tag+'Rim',12,hi,1.1)
    out+=box(4,4,124,162,'#111423',10,'#161124',1.3)
    out+=box(5,6,122,158,'@warp',9,o=.4)
    out+=card_scene(key)
    arch='M9 136V34Q9 15 66 9Q123 15 123 34V136'
    out+=path(arch,'none',t,1.6)
    out+=stitch('M6 134V23Q6 9 18 8H115Q126 8 126 20V134',hi,1.2,.87,'2 4')
    corner=path('M5 37L5 14 12 6 41 6Q12 12 5 37Z','@'+tag+'Rim',hi,.7)
    corner+=path('M8 23L8 14 15 8H26L15 13Z','#17162a')
    corner+=diamond(12,13,3,hi)
    corner+=path('M7 109Q8 122 21 124L8 128Z',t)
    out+=corner+group(corner,132,0,-1,ky=1)
    out+=path('M40 7L54 6 66 17 77 7H93L77 11 66 23 55 11Z',INK,t,1)
    out+=diamond(66,9,5,t,hi,.8)
    out+=path('M4 131Q21 121 66 119Q110 121 128 131V155L121 163 71 164 66 168 61 164 11 163 4 155Z','@banner',t,1.6)
    out+=path('M8 133Q66 111 124 133M10 155L15 160 54 160M122 155L117 160 78 160','none',hi,1,.65)
    for x in [10,122]:
        out+=diamond(x,143,2.5,t)
    out+=diamond(66,163,3.7,t,hi,.65)
    if tag=='soul':
        for side in [0,1]:
            strand=path('M6 19V154','none','#448ed0',5,.54)
            for y in range(27,151,10):
                strand+=line(2,y+3,10,y-2,'#ceffff',1.55)
            out+=group(strand,132 if side else 0,0,-1 if side else 1,ky=1)
        for i,part in enumerate([] if art_only else key.split('_')):
            x,y=111,25+32*i
            out+=circ(x,y,15,INK,ICE,1.8)+circ(x,y,12,'#11466a','#37789b',1)
            out+=use(part if part!='silk' else 'spider',x-12,y-12,.12)
    else:
        out+=diamond(111,26,11,'#111a2a',t,1.3)+group(tag_icon(tag),111,26,.85)
    if art_only:return out
    out+=txt(66,151,name,24 if small else 19 if len(name)>4 else 21,ICE if tag=='soul' else IVORY,True,space=1 if len(name)<4 else 0,shadow=1)
    out+=gem(19,23,1 if tag=='spell' else 2,size=24 if small else 20)
    if tag!='spell':out+=gem(19,60,1,size=24 if small else 20)
    return out


def face(key,x,y,k=1,rot=0,state='ready'):
    s=''
    if state=='selected':
        s+=glow(66,84,131,158,'gold',.8)+box(-3,-3,138,175,'none',15,'#fff2bd',3)
    if CARDS[key][1]=='soul':
        s+=glow(66,83,120,134,'aqua',.68)
    s+=use(('small-' if k<.89 else 'face-')+key)
    if state=='selected':
        s+=star(102,2,15,'#fffdcb')+star(-1,119,10,GOLD)
    if state in ('broken','short'):
        s+=box(2,1,128,168,'#070e1c',10,o=.16)+crop('art-frame',box(6,8,120,112,'#070e1c',6,o=.58))
        if state=='short':
            s+=gem(19,23,2,True)+gem(19,60,1,True)
            s+=diamond(70,87,16,'#4c192c',RED,1.4)+txt(70,95,'!',22,'#ffcdc1')
        else:
            s+=path('M101 4L77 41 90 59 49 91 74 99 51 121','none','#0c0c15',8)
            s+=path('M101 4L77 41 90 59 49 91 74 99 51 121','none','#f57158',1.3)
            s+=group(box(-78,-13,156,26,'#422533',3,'#0e1018',2)+stitch('M-78 -9H78M-78 9H78',RED)+
                     path('M-9 -10L10 10M9 -10L-10 10','none',RED,5),66,89,1,-28)
    return group(group(s,-66,-86),x,y,k,rot)


def needle_mark(x,y,k=1):
    d=group(needle(65),-21,22,1,-46)
    d+=path('M-21 23C-58 48 -30 -28 -6 -9S23 25 31 -8Q33 -23 17 -20','none',ICE,2)
    d+=star(-18,-20,9,ICE)+star(14,23,6,ICE)
    return group(d,x,y,k)
