"""Felt, spool, table, metalwork, and illuminated thread. No bitmap input."""
from faces import *


def bench_defs():
    out=grad('burl',['482b2c','2d1b25','170f1a','2e1e24','492629'],'h')
    out+=grad('brass',['f6e4b1','9e684b','342335','c28654','ffe397'],'h')
    out+=grad('thread',['1d3855','8ca39d','3a6471','102337'],'h')
    out+=grad('wax',['572f32','d49a69','84523b','412634'],'h')
    out+=grad('rug',['294458','193347','101c31','0c1323'],'r')
    out+=grad('rugDark',['192b3b','121d2d','0b1524','080e1d'],'r')
    out+=grad('edgeShadow',['101222/0','0b0a19/.07','07070e/.36','02030b/.83'],'r')
    out+=grad('tray',['1b2735','141c2a','0c111c'])
    out+=grad('fadeDeck',['0b1322/0','0b1322/.8','0b1322/.96','0b1322/0'])
    return out


def curl(x,y,k=1,color='#b9986e',rot=0):
    twig=path('M0 0Q52 -5 93 -52Q75 -29 62 -9Q92 -31 123 -18C162 -4 139 -42 127 -30Q122 -25 132 -24M62 -9Q40 -4 39 5L86 -3M97 -52Q113 -56 116 -73M3 0Q38 -8 56 -30','none',color,1.7)
    twig+=path('M43 -11Q65 -30 61 -44Q42 -36 43 -11M71 -30Q75 -55 101 -62Q82 -40 71 -30M31 -6Q28 -23 51 -26Q39 -10 31 -6M77 -18Q95 -35 124 -27Q94 -24 77 -18',color)
    twig+=diamond(98,-7,5,color,ratio=.84)+star(104,-45,7,color)
    return group(twig,x,y,k,rot)


def weave(w,h,dark=False):
    x=w//2
    r=Random(42)
    z=box(0,0,w,h,'@rugDark' if dark else '@rug')
    z+=box(0,0,w,h,'@warp',o=.25)
    for i in range(260):
        y=r.randrange(h)
        z+=line(r.randrange(w),y,r.randrange(w),y+r.choice([-3,3]),r.choice(['#ffe0c2','#031323']),r.uniform(.4,2),.045)
    motif=''
    for i in range(7):
        t=i*28
        motif+=stitch(f'M{t} 0Q{t+142} 78 {t-10} 224T{t+38} 513T{t} 738','#608095',1,.4)
    for side in [1,-1]:
        a=group(motif,-24,0,o=.42)
        for i in range(3):a+=group(curl(28,120+i*158,.92,'#63758a'),o=.2)
        z+=group(a,0 if side==1 else w,0,side,ky=1)
    return z


def wood(w,h):
    z=''
    r=Random(4267)
    for x in range(-60,w+128,96):
        z+=box(x,0,96,h,'@burl',2,'#100e14',2)
        for i in range(44):
            a=x+r.randrange(5,94)
            y=r.randrange(-90,h)
            z+=path(f'M{a} {y} q{r.randrange(-16,16)} 34 -4 61 t4 {r.randrange(42,128)}','none',r.choice(['#d47f49','#0d080c']),r.uniform(.6,3),r.uniform(.07,.21))
        z+=line(x+3,0,x+3,h,'#b07543',1.2,.3)
    return z


def spool():
    s=oval(2,47,41,17,INK,o=.7)+oval(0,38,42,12,'@brass',INK,2)
    s+=box(-32,-39,64,77,'@thread',9,INK,2)
    for i in range(25):
        s+=path(f'M-31 {i*2.82-34}q30 14 62 -1','none','#c9d8bd',.8,.47)
    s+=path('M-30 -30Q-6 -1 30 28M-28 37Q-13 8 29 -17M-31 26L31 -30','none','#a7d5cd',1.6,.55)
    s+=oval(0,-32,42,14,'@brass',INK,2)+oval(0,-38,42,16,'#85543e','#face97',2)
    s+=oval(0,-38,32,11,'#543734','#d7a671',1)+oval(0,-38,13,6,INK,'#c1865c',2)
    return s


def candle(size):
    s=glow(0,0,84,113,'coal',.82)+glow(0,-12,54,56,'warm',.83)
    s+=oval(0,size+1,27,10,'#6d4741','#e09a4c',2)
    s+=box(-15,0,30,size,'@wax',4,INK,1.3)
    s+=path('M-15 -1Q4 5 15 -2Q16 35 11 23T2 30T-4 12T-9 16T-15 -1Z','#df9f62')
    s+=oval(0,0,15,5,'#ffdf9e')+line(0,0,-1,-11,'#56282b',3)
    s+=path('M-1 -4Q-12 -14 3 -39Q2 -28 8 -18Q11 -8 -1 -4Z','#ff9c32')
    s+=path('M-1 -4Q-8 -9 2 -28Q2 -17 5 -13Q6 -5 -1 -4Z','#fffacd')
    return s+glow(0,-13,35,37,'warm',.66)


def shears():
    s=''
    for side in [1,-1]:
        half=oval(25,65,17,28,'none',INK,9)+oval(25,65,17,28,'none','@metal',5)
        half+=path('M12 48L-8 0 -27 -105Q-12 -99 4 0L31 39 26 42Z','@steel',INK,2)
        half+=path('M-26 -102L-4 -1 22 43 -7 0Z','#fedeb5')
        s+=group(half,0,0,side,ky=1)
    return s+stud(0,2,7)


def table(w,h=520):
    mid=w//2
    cloth=weave(w,h,True)
    for side in [1,-1]:
        d=f'M-1 0H160Q210 120 137 278T105 545H0Z'
        edge='M145 0Q194 120 122 278T90 545'
        a=path(d,'#00000d','none',1,.6)+path(d,'#301d28',o=.75)
        a+=path(edge,'none','#82544c',12)+path(edge,'none','#3e2632',8)+stitch(edge,'#c69763',1.8,.86,'7 6')
        for i in range(14):
            y=89+i*32
            x=161-90*(1-cos((y-122)*pi/302))*.5
            a+=diamond(x+12,y,2.7,'#ce8c50')
        cut='M136 0Q185 120 113 278T81 545H0V0Z'
        a+='<clipPath id="desk%d">'%side+path(cut,INK)+'</clipPath>'
        a+=crop('desk%d'%side,wood(238,h))
        cloth+=group(a,0 if side==1 else w,0,side,ky=1)
    cloth+=group(candle(69),65,153,1.14)+group(candle(42),109,198,.77)
    cloth+=group(candle(75),w-47,175,.87)+group(candle(47),w-89,158,.6)
    cloth+=group(shears(),w-78,362,.91,34)
    cloth+=group(spool(),43,360,.93,25)
    cloth+=path('M36 374C83 391 68 296 122 301S136 371 115 347S188 301 226 346','none','#8daca9',2)
    for i in range(3):cloth+=group(needle(93),w-108+i*17,268,1,-50+i*8)
    cloth+=box(0,0,w,h,'@edgeShadow',o=.28)
    for x,y in [(65,138),(109,187),(w-47,161),(w-89,148)]:cloth+=glow(x,y,24,42,'warm',.95)+star(x,y,9,'#fffcd8')
    return cloth


def mandala(x,y,r,bronze=False):
    c='#b69163' if bronze else '#a2e8ff'
    scene=glow(0,0,305,289,'aqua' if not bronze else 'gold',.37)
    for rad,sw,opacity in [(167,3,.18),(163,1,.8),(156,1,.45),(128,1,.45),(131,3,.23),(110,1,.4)]:
        scene+=circ(0,0,rad,'none',c,sw,opacity)
    scene+=circ(0,0,151,'none',c,1.6,.69,'stroke-dasharray="4 7"')
    for j in range(48):
        a=line(0,-164,0,-151 if j%3==0 else -160,c,1.2)
        if j%6==0:
            a+=diamond(0,-165,6,'#172536',c,1.6,1.85)+star(0,-164,6,c)
            a+=path('M-45 -123Q-26 -123 0 -152Q30 -118 46 -123L0 -138Z',c,o=.62)
        if j%6==3:a+=diamond(0,-141,4,c)
        scene+=group(a,rot=j*7.5)
    return group(scene,x,y,r/167)


def strand(x1,y1,x2,y2,sign):
    r=Random(221)
    dx=x2-x1
    a=x1+dx*.33
    b=x1+dx*.72
    s=''
    for d in [1,-1]:
        curve=f'M{x1} {y1} C{f(a)} {y1-93*d} {f(b)} {y2+112*d} {x2} {y2}'
        s+=path(curve,'none','#269efa',11,.11)+path(curve,'none','#40baff',5,.46)
        s+=path(curve,'none','#aeedff',1.6,.9) if d==1 else stitch(curve,'#dbfaff',1.65,.89,'4 6')
    for i in range(21):
        x=r.uniform(min(x1,x2),max(x1,x2))
        y=r.uniform(y1-50,y1+44)
        s+=glow(x,y,7,7,'aqua',.65)+star(x,y,r.uniform(1.1,4.2),ICE)
    s+=glow(x2,y2,70,61,'aqua',.75)+star(x2,y2,13,IVORY)
    return s


def button(x,y,w,h,label,primary=False):
    s=ribbon(0,0,w,h,'@button' if primary else '@felt','#fff0b0' if primary else '#91a4b2',not primary)
    if primary:
        s+=path(angular('',4,4,w-8,h-8,7),'none','#8e482d',1.4)
        s+=stitch(angular('',7,7,w-14,h-14,6),'#ffefaf',1.2,.9)
        for off in [17,w-17]:s+=diamond(off,h/2,3.2,'#954927')
    return group(s+txt(w/2,h/2+8,label,25 if primary else 21,'#3a1d17' if primary else IVORY,True,space=2),x-w/2,y-h/2)


def craft_header(w):
    c=w//2
    s=box(0,0,w,76,'@tray')+box(0,0,w,76,'@warp',o=.21)
    s+=line(0,76,w,76,'#080b10',4)+line(0,74,w,74,'#997551',1.7)
    s+=stitch(f'M0 69H{w}','#c1ad95',1,.66,'5 6')
    s+=path('M45 24L30 37 45 51M31 37H61','none',IVORY,2.8)
    s+=line(83,18,83,56,'#86725c',1)+needle_mark(126,37,.78)
    s+=txt(164,49,'缝魂工坊',33,IVORY,True,'start',2)
    s+=diamond(338,37,3,'#9f8669')+txt(363,45,'第 2 夜',20,'#bbc7cc',False,'start')
    x=w-656
    s+=txt(x+55,45,'领主遗物',20,SILVER,True)+line(x+128,27,x+128,49,'#776153',1)
    s+=txt(x+203,45,'修复调防',20,SILVER,True)+line(x+277,27,x+277,49,'#776153',1)
    s+=circ(x+327,37,13,'#97613f','#f2cb83',2)+diamond(x+327,37,5,'#efbe7d')+txt(x+355,45,'2',21,IVORY)
    s+=button(w-140,36,226,52,'前往侦察  ›')
    return s


def workshop(w,variant='stationed'):
    recalled=variant!='stationed'
    swap=variant=='mobile'
    c=w//2
    dx=322+(w-1280)*.18
    z=layer('靛布、木台与缝具',table(w))
    a=glow(c,228,412,228,'aqua',.22)+mandala(c,214,185)
    for side in [-1,1]:
        x=c+dx*side
        a+=mandala(x,216,132,True)
        a+=strand(x-side*41,204,c+side*82,217,side)
        a+=group(needle(86),x-side*76,182,1,24 if side<0 else 156)
        a+=group(curl(0,0,1.12,'#8e987b'),x+side*46,319,side,ky=1,o=.69)
    z+=layer('缝合台、牵引线',a)
    z+=layer('主体与副材',face('spider' if swap else 'tower',c-dx,218,1.2,-7)+face('tower' if swap else 'spider',c+dx,218,1.2,7))
    a=face('spider_tower' if swap else 'tower_silk',c,215,1.42)
    a+=glow(c-86,123,27,31,'snow',.85)+star(c-86,123,19,'#e5ffff')+star(c+93,300,15,ICE)
    a+=box(0,333,w,129,'@fadeDeck')
    for side in [-1,1]:
        x=c+dx*side
        a+=txt(x,359,'主 体' if side<0 else '副 材',24,IVORY,True,shadow=2)
        a+=sep(x,374,108,'#a58b67')
        a+=txt(x,401,'西门驻城' if side<0 and not recalled else '起手',18,SILVER)
    effect='移动远射  ·  每 1.9 秒造成 12 伤害' if swap else '命中减速 50%  ·  持续 2 秒'
    detail='驻城  驻守至阵亡     /     战术  增援 6 秒' if swap else '驻城  每箭 12 伤害     /     战术  全路 36 伤害'
    a+=txt(c,375,effect,24,ICE,True,shadow=1)
    a+=txt(c,409,detail,18,IVORY)
    z+=layer('成品与继承效果',a)
    x=c-191
    a=glow(x,273,56,48,'aqua',.8)+circ(x,273,32,'#112038','#b89d78',2)+circ(x,273,27,'#213240','#5b7180')
    a+=group(path('M-15 -5H14L7 -12M15 5H-14L-7 12','none',IVORY,3),x,273)
    a+=txt(x,327,'交换',18,IVORY,True,shadow=1)
    a+=button(c,458,276,59,'确认缝合',True)
    a+=txt(c-228,466,'重新选择',20,SILVER,True)
    a+=txt(c+234,466,'消耗 2 张牌',18,SILVER)
    z+=layer('交换与确认',a)
    z+=layer('工坊导航',craft_header(w))
    z+=layer('分区选牌',stock(w,recalled,swap))
    return z+layer('纸面肌理',box(0,0,w,720,'@etch',o=.12))


def stock(w,recalled,swap):
    s=box(0,505,w,215,'@tray')+box(0,505,w,215,'@warp',o=.21)
    s+=line(0,505,w,505,'#050c16',4)+line(0,506,w,506,'#a88763',1.5)
    s+=stitch(f'M0 512H{w}','#d5c3a8',1,.53,'5 6')
    step=(w-92)/(10 if recalled else 11)
    opening=['bell' if w==1600 else 'frost','spider','pulse','pulse','warden']
    west=['tower','tower','warden']
    if recalled:
        opening=['tower']+opening[:-1]
        west=west[1:]
    for name,cards,start in [('起手',opening,0),('西门驻城',west,5),('东门驻城',['tower','tower','warden'],5+len(west))]:
        x0=25+start*step+(0 if start==0 else 21 if start==5 else 42)
        marks={1:'副材'} if start==0 else {0:'主体'} if start==5 else {}
        if recalled:
            marks={0:'副材' if swap else '主体',2:'主体' if swap else '副材'} if start==0 else {}
        if start:
            s+=line(x0-10,529,x0-10,699,'#6e6c65',1)
        s+=txt(x0+6,545,name+'   '+str(len(cards)),19,IVORY,True,'start')
        for i,key in enumerate(cards):
            x=x0+step*(i+.5)
            s+=face(key,x,631,.775)
            if i in marks:
                s+=glow(x,575,61,24,'aqua',.78)
                s+=box(x-51,563,102,135,'none',9,ICE,2)
                s+=ribbon(x-30,549,60,27,'#244966',ICE,False)
                s+=txt(x,570,marks[i],18,'#e9ffff',True)
    s+=txt(w-174,545,'牌堆  4  ›' if recalled else '牌堆  3  ›',18,IVORY)+txt(w-62,545,'材料  0',18,'#a0acb9')
    return s


def plate(w):
    c=w/2
    z=layer('深靛织物',weave(w,720)+box(0,0,w,720,'@edgeShadow',o=.56))
    s=''
    for off in [13,20]:
        s+=box(off,off,w-2*off,720-2*off,'none',20,'#917652',1.35 if off==13 else .8)
    for sx in [1,-1]:
        for sy in [1,-1]:
            corner=curl(20,68,.44,'#ac9365') if sy==1 else curl(20,96,.78,'#ac9365')
            s+=group(corner,0 if sx==1 else w,0 if sy==1 else 720,sx,ky=sy)
    s+=needle_mark(119,77,1.08)+txt(178,91,'缝魂牌录',41,IVORY,True,'start',4,2)
    s+=gem(w-409,75,2)+txt(w-377,83,'驻城费用',21,IVORY,True,'start')
    s+=gem(w-222,75,1)+txt(w-190,83,'战术费用',21,IVORY,True,'start')
    s+=sep(c,125,w-116)
    z+=layer('牌录与费用图例',s)
    left=116
    step=(w-2*left)/4
    s=''
    for i,(name,key) in enumerate([('建筑','tower'),('生物','spider'),('法术','pulse'),('缝魂造物','tower_silk')]):
        x=left+step*(i+.5)
        color='#'+THEMES[CARDS[key][1]][0]
        s+=glow(x,267,177,185,CARDS[key][1]+'Light',.31)
        s+=face(key,x,263,1.30)
        s+=txt(x,413,name,23,IVORY,True,space=2)
        for d in [-1,1]:s+=diamond(x+d*74,404,3.5,color)
    z+=layer('四种卡面',s)
    s=sep(c,445,w-152,'#a38766')
    for i,(name,key,state) in enumerate([('可用','warden','ready'),('灵力不足','frost','short'),('选中','spider_tower','selected'),('损坏','tower','broken')]):
        x=left+step*(i+.5)
        s+=face(key,x,558-(10 if state=='selected' else 0),1,0,state)
        s+=txt(x,680,name,20,GOLD if i==2 else SILVER,True,space=2)
    z+=layer('四种状态 · 实际手牌尺寸',s)
    return z+layer('纸面肌理',box(0,0,w,720,'@etch',o=.12))
