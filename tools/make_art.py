#!/usr/bin/env python3
"""Zeichnet alle Bilder von Wichtelwurf und schreibt app/art.inc.

Sprites: w, h, dann je Zeile: Zahl der Laeufe, Laeufe (oberes Nibble Farbe,
unteres Laenge-1). Farbe 13 = durchsichtig.
Landschaft: 624 x 364, je Zeile: Laufzahl von Drittel 1 und 2, dann Laeufe aus
(Laenge, Farbpaar); oberes Nibble gilt fuer gerade, unteres fuer ungerade x.
So bleiben auch gerasterte Flaechen klein. Gleiche Zeilen werden geteilt.
Copyright 2026 Johannes Möller, Syhra - Apache License 2.0"""
from pathlib import Path
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw
PAL = [(0,0,0),(0,0,170),(0,170,0),(0,170,170),(170,0,0),(170,0,170),(170,85,0),(170,170,170),
       (85,85,85),(85,85,255),(85,255,85),(85,255,255),(255,85,85),(255,85,255),(255,255,85),(255,255,255)]
(BLACK,BLUE,GREEN,CYAN,RED,VIOLET,BROWN,LGREY,DGREY,LBLUE,LGREEN,LCYAN,LRED,T,YELLOW,WHITE) = range(16)
OS = 8
HAT, BAL = RED, VIOLET            # diese beiden Farben tauscht das Spiel aus
SKIN = YELLOW


class C:
    def __init__(s, w, h, bg=T):
        s.w, s.h = w, h
        s.im = Image.new('L', (w*OS, h*OS), bg); s.d = ImageDraw.Draw(s.im)
    def b(s, b): x0,y0,x1,y1 = [v*OS for v in b]; return [x0,y0,x1-1,y1-1]
    def p(s, pts): return [v*OS for v in pts]
    def rect(s, x0,y0,x1,y1,c): s.d.rectangle(s.b((x0,y0,x1,y1)), fill=c)
    def ell(s, x,y,rx,ry,c,o=None,w=1.1):
        if o is not None: s.d.ellipse(s.b((x-rx-w,y-ry-w,x+rx+w,y+ry+w)), fill=o)
        s.d.ellipse(s.b((x-rx,y-ry,x+rx,y+ry)), fill=c)
    def rnd(s, x0,y0,x1,y1,r,c,o=None,w=1.1):
        if o is not None: s.d.rounded_rectangle(s.b((x0-w,y0-w,x1+w,y1+w)), (r+w)*OS, fill=o)
        s.d.rounded_rectangle(s.b((x0,y0,x1,y1)), r*OS, fill=c)
    def poly(s, pts, c, o=None, w=1.1):
        if o is not None:
            q = pts + pts[:2]
            for i in range(0, len(pts), 2): s.line(q[i:i+4], 2*w, o)
        s.d.polygon(s.p(pts), fill=c)
    def line(s, pts, w, c):
        s.d.line(s.p(pts), fill=c, width=max(1, round(w*OS)))
        for i in range(0, len(pts), 2): s.ell(pts[i], pts[i+1], w/2, w/2, c)
    def limb(s, pts, w, c, ow=1.1): s.line(pts, w+2*ow, BLACK); s.line(pts, w, c)
    def done(s, bias=1.35):
        a = np.asarray(s.im).reshape(s.h,OS,s.w,OS).transpose(0,2,1,3).reshape(s.h,s.w,OS*OS)
        n = np.stack([(a==c).sum(2) for c in range(16)],2).astype(float); n[:,:,BLACK] *= bias
        return n.argmax(2)

# ------------------------------------------------------------------ Wichtel
def head(c, x, y, s, tip=0.0, eyes='open', mouth='grin', snowy=False, look=0):
    """Kopf mit Bart und Zipfelmuetze; (x, y) = Mitte der Nase, s = Massstab"""
    L = lambda *v: [x+v[i]*s if i%2==0 else y+v[i]*s for i in range(len(v))]
    w = 1.1 if s > .8 else .8
    c.poly(L(-10,1,-11,7,-8,12,-4,13,0,17,4,13,8,12,11,7,10,1), WHITE, BLACK, w)       # Bart
    for a in (-5,0,5): c.line(L(a,10,a*.9,13), .9, LGREY)
    c.ell(x-11.5*s,y+.5*s,2.6*s,3.2*s,SKIN,BLACK,w); c.ell(x+11.5*s,y+.5*s,2.6*s,3.2*s,SKIN,BLACK,w)
    c.ell(x,y-1*s,10*s,7.5*s,SKIN)
    c.poly(L(-10,3,-6,4,0,5,6,4,10,3,9,9,-9,9), WHITE)
    hc = HAT
    c.poly(L(-11,-6, -7,-15, -2+tip*.4,-22, 5+tip,-26, 7+tip,-23, 6+tip*.4,-16, 11,-6), hc, BLACK, w)
    c.line(L(-6,-11,-1+tip*.3,-19), 1.6*s, LRED)
    c.ell(x+(7+tip)*s,y-25*s,3.4*s,3.4*s,YELLOW,BLACK,w)
    c.rnd(x-12*s,y-9*s,x+12*s,y-5*s,2*s,WHITE,BLACK,w)
    for a in (-7,-1,5): c.line(L(a,-6.2,a+2,-6.2), .8, LGREY)
    if eyes == 'open':
        for e in (-4.2,4.2):
            c.ell(x+e*s,y-2*s,2.9*s,3.2*s,WHITE,BLACK,.7*s)
            c.ell(x+(e+look)*s,y-1.6*s,1.3*s,1.7*s,BLACK)
    elif eyes == 'shut':
        for e in (-4.4,4.4): c.line(L(e-2.4,-1,e,-2.8,e+2.4,-1), 1.3*s, BLACK)
    else:
        for e in (-4.4,4.4):
            c.line(L(e-2,-4,e+2,0), 1.3*s, BLACK); c.line(L(e-2,0,e+2,-4), 1.3*s, BLACK)
    c.ell(x,y+2*s,3.3*s,2.7*s,LRED,BLACK,.8*s); c.ell(x-1*s,y+1*s,.9*s,.7*s,WHITE)
    if mouth == 'grin': c.poly(L(-4,6.5,4,6.5,2,9.5,-2,9.5), BLACK); c.rect(*L(-2.6,6.6,2.6,7.6), WHITE)
    elif mouth == 'tongue': c.poly(L(-4,6.5,4,6.5,3,9,-3,9), BLACK); c.rnd(*L(-1.8,7.5,2.2,13),1.6*s,LRED,BLACK,.7*s)
    else: c.ell(x,y+8*s,2*s,2*s,BLACK)
    if snowy:
        for a,b,r in ((-8,-10,4),(-1,-12,4.6),(6,-10,4),(9,3,3),(-9,4,3)): c.ell(x+a*s,y+b*s,r*s,r*.75*s,WHITE)
        for a,b in ((-6,-7.6),(3,-8)): c.line(L(a,b,a+4,b), 1, LCYAN)

def body(c, x, y, s, swing=0, arms=((-9,-8),(10,6)), coat=CYAN):
    """Mantel, Beine; (x, y) = Halsmitte"""
    L = lambda *v: [x+v[i]*s if i%2==0 else y+v[i]*s for i in range(len(v))]
    for k in (-1,1):
        c.limb(L(k*3.5,14,k*3.5+swing,20),3.4*s,BLUE)
        c.rnd(*L(k*3.5+swing-3.4,20,k*3.5+swing+3.8,23.5),1.5*s,BROWN,BLACK,.9)
    c.poly(L(-5,0,5,0,8.5,15,-8.5,15), coat, BLACK)
    c.line(L(-7.6,13.6,7.6,13.6), 2*s, WHITE)
    for ax, ay in arms:
        k = -1 if ax < 0 else 1
        c.limb(L(k*5,3,ax,ay),3.4*s,coat); c.ell(x+ax*s,y+ay*s,2.7*s,2.7*s,LGREEN,BLACK)

def balloon(c, x, y, r):
    c.poly([x-2.5,y+r*1.16+3,x+2.5,y+r*1.16+3,x,y+r*1.05],BAL,BLACK)
    c.ell(x,y,r,r*1.14,BAL,BLACK); c.ell(x-r*.4,y-r*.45,r*.2,r*.3,WHITE)
    c.d.arc(c.b((x-r*.78,y-r*.9,x+r*.78,y+r*.9)),20,75,fill=BLACK,width=OS)

def flyer(f):
    c = C(44,86); sw = (-1.6,1.6)[f]
    balloon(c,29,15,12.5); c.line([29,33,30,46],1,BLACK)
    body(c,20,59,.95,sw,arms=((-12,(-3,3)[f]),(10.5,-12)))
    head(c,20,50,.86,tip=(-1,1.5)[f],look=(-.7,.7)[f]); return c.done()

def fall(f):
    """getroffen: schwebt am Regenschirm herab"""
    c = C(44,86); x = 22; d = (-2,2)[f]
    c.d.pieslice(c.b((x-20+d,2,x+20+d,36)),180,360,fill=BLACK)
    c.d.pieslice(c.b((x-18.8+d,3.2,x+18.8+d,35)),180,360,fill=BAL)
    c.d.pieslice(c.b((x-7+d,3.2,x+7+d,35)),180,360,fill=WHITE)
    for k in (-12.6,0,12.6): c.ell(x+d+k,20,5.4,3,T)
    c.line([x-18+d,19,x-13+d,17.4],1,BLACK)
    c.line([x+d,18,x+9,52],1.2,BLACK)
    body(c,x,61,.92,-(-1.5,1.5)[f],arms=((-11,4),(10,-9))); head(c,x,51,.82,tip=d*.6,eyes='x',mouth='o',snowy=True)
    return c.done()

def mini(f, hit=False):
    c = C(26,46)
    if hit:
        c.d.pieslice(c.b((2,1,24,21)),180,360,fill=BLACK); c.d.pieslice(c.b((3,2,23,20)),180,360,fill=BAL)
        c.line([13,11,16,29],.9,BLACK)
    else: balloon(c,17,8.5,7); c.line([17,19,17,26],.9,BLACK)
    body(c,12,33,.5,(-1.5,1.5)[f],arms=((-10,-1+4*f),(9,-10)))
    head(c,12,28,.52,tip=(-1,1)[f],eyes='x' if hit else 'open',mouth='o' if hit else 'grin',snowy=hit); return c.done()

def sled(f):
    c = C(70,54)
    c.line([10,48,56,48,62,46,64,41],3.4,BLACK); c.line([10,48,56,48,62,46,64,41],1.5,YELLOW)
    for x in (20,46): c.line([x,41,x,47],2.6,BLACK)
    c.rnd(11,37.5,56,41.5,1.5,BROWN,BLACK); c.line([14,38.8,53,38.8],.9,YELLOW)
    o = (-2,2)[f]                                       # Schal flattert
    c.poly([28,24,14,22+o,4,25-o,4,30-o,15,27+o,28,30],LGREEN,BLACK); c.line([8,25-o*.6,8,29-o*.6],1.6,WHITE); c.line([15,23+o,15,26+o],1.6,WHITE)
    c.limb([34,36,48,35],4.4,BLUE); c.rnd(46,29.5,51,37,1.6,BROWN,BLACK)
    c.poly([28,24,40,24,42,37,26,37],CYAN,BLACK); c.limb([37,28,47,(24,22)[f]],3.6,CYAN); c.ell(48,(24,22)[f],2.6,2.6,LGREEN,BLACK)
    head(c,34,20,.74,tip=(-17,-15)[f],look=1); return c.done()

def roll(n, size=50, s=1.0):
    """getroffen: rollt als Schneekugel weiter"""
    c = C(size,size); m = size/2; r = 17*s
    a0 = n*math.pi/2
    def P(a, d): return m+math.cos(a0+a)*d*s, m+math.sin(a0+a)*d*s
    for a in (1.9,2.5):
        x,y = P(a,20); x2,y2 = P(a,13); c.limb([x2,y2,x,y],3.4*s,BLUE); c.ell(x,y,3*s,2.6*s,BROWN,BLACK)
    x1,y1 = P(-1.0,14); x2,y2 = P(-.3,14); x3,y3 = P(-.75,24.5)
    c.poly([x1,y1,x3,y3,x2,y2],HAT,BLACK); c.ell(x3,y3,2.8*s,2.8*s,YELLOW,BLACK)
    c.ell(m,m,r,r,WHITE,BLACK)
    c.d.arc(c.b((m-r*.82,m-r*.82,m+r*.82,m+r*.82)),15,110,fill=LCYAN,width=int(2.6*s*OS))
    for e in (-.62,-.18):
        x,y = P(e-.25,10); c.ell(x,y,2.2*s,2.2*s,BLACK); c.ell(x-.5,y-.5,.7,.7,WHITE)
    x,y = P(-.7,4.6); c.ell(x,y,2.8*s,2.6*s,LRED,BLACK,.8)
    return c.done()

def skier(f):
    c = C(36,38)
    c.line([4,33,28,35,33,32],2.8,BLACK); c.line([4,33,28,35,33,32],1.2,LRED)
    c.line([8,20,(3,5)[f],33],1.1,BLACK); c.line([24,22,(29,26)[f],34],1.1,BLACK)
    body(c,16,18.5,.6,0,arms=((-12,3),(12,5))); head(c,17,14,.55,tip=-9+3*f,look=.8); return c.done()

def peek(kind):
    c = C(44,46)
    if kind == 'hit': head(c,22,29,1,tip=-4,eyes='x',mouth='o',snowy=True)
    else:
        up = kind == 'b'
        head(c,22,29,1,tip=(0,3)[up],mouth=('grin','tongue')[up],eyes=('open','shut')[up],look=(1,0)[up])
        for k in (-1,1): c.ell(22+k*16,(41,25)[up],3.6,3.6,LGREEN,BLACK); c.limb([22+k*16,(44,30)[up],22+k*15,46],3,CYAN) if up else None
        if up:
            for k in (-1,1): c.ell(22+k*16,25,3.6,3.6,LGREEN,BLACK)
    c.rect(8,45,36,46,T) if False else None
    return c.done()

def owl(f):
    """Eilpost-Eule: 0 Fluegel oben, 1 Mitte, 2 unten, 3 erschrocken"""
    c = C(60,46); x,y = 30,23
    tipy = (4,20,38,6)[f]
    for k in (-1,1):
        c.poly([x+k*7,y-4, x+k*17,(y+tipy)/2-6, x+k*28,tipy, x+k*25,tipy+(9,6,-3,9)[f], x+k*18,(y+tipy)/2+7, x+k*7,y+8],BROWN,BLACK)
        for q in (.45,.7): c.line([x+k*(8+18*q),y+(tipy-y)*q+1, x+k*(7+18*q),y+(tipy-y)*q+6],1.1,YELLOW)
    c.ell(x,y+3,10.5,13,BROWN,BLACK); c.ell(x,y+7,7,8,YELLOW)
    for a,b in ((-3,5),(3,5),(0,8),(-3,11),(3,11)): c.line([x+a-1,y+b,x+a+1,y+b],1.1,BROWN)
    for k in (-1,1): c.poly([x+k*4,y-9,x+k*10,y-15,x+k*10,y-6],BROWN,BLACK)
    big = f == 3
    for k in (-1,1):
        c.ell(x+k*4.7,y-3,4.5,4.7,WHITE,BLACK); c.ell(x+k*4.7,y-3,(2.2,1.1)[big],(2.6,1.1)[big],BLACK)
        if not big: c.ell(x+k*4.7-.8,y-4,.8,.8,WHITE)
    c.poly([x-2,y+.5,x+2,y+.5,x,y+4.5],LRED,BLACK,.7)
    c.rnd(x-8,y+14,x+8,y+22,.8,WHITE,BLACK); c.line([x-7,y+15,x,y+19,x+7,y+15],.9,DGREY); c.ell(x,y+18.6,1.7,1.7,LRED)
    if big:
        for a,b in ((8,38),(48,40),(52,30),(6,28)): c.ell(a,b,1.6,2.8,BROWN,BLACK,.8)
        c.rnd(7,1,11,8,1,YELLOW,BLACK,.8) if False else None
    return c.done()

def splat(n):
    c = C(32,30); rnd = random.Random(5); r = (6,9,7)[n]
    if n < 2: c.ell(16,15,r,r*.9,WHITE,LCYAN)
    for i in range(9):
        a = i*math.tau/9+.2; d = (7,11,13)[n]*(.85+.3*rnd.random()); q = (2.6,2.2,1.3)[n]
        c.ell(16+math.cos(a)*d,15+math.sin(a)*d*.9,q,q,WHITE,LBLUE,.7)
    if n == 1: c.ell(16,15,4,3.5,LCYAN)
    return c.done()

def pop(n):
    c = C(32,30); k = (8,14)[n]
    pts = []
    for i in range(16):
        a = i*math.tau/16; d = k if i%2==0 else k*.5; pts += [16+math.cos(a)*d,15+math.sin(a)*d]
    c.poly(pts,(YELLOW,BAL)[n],BLACK,.9); c.ell(16,15,k*.3,k*.3,WHITE); return c.done()

def ball(d):
    c = C(d+2 & ~1, d+2 & ~1); m = c.w/2; r = d/2-1
    c.ell(m,m,r,r,WHITE,BLUE,1); c.d.arc(c.b((m-r*.8,m-r*.8,m+r*.8,m+r*.8)),0,100,fill=LCYAN,width=int(OS*max(1,r*.25))); return c.done()

def lantern(on):
    c = C(18,24); c.line([9,0,9,5],1,BLACK)
    c.rnd(3,6,15,19,4,YELLOW if on else DGREY,BLACK); c.rnd(5.5,4,12.5,6.5,1,BROWN,BLACK,.8); c.rnd(5.5,18.6,12.5,20.6,1,BROWN,BLACK,.8)
    if on: c.ell(9,12.5,3,4.2,WHITE); c.ell(9,13.6,1.4,2.2,LRED)
    for x in (6.2,11.8): c.line([x,7,x,18],.8,BROWN if on else BLACK)
    return c.done()

def snowman(k):
    c = C(64,90); x = 31; up = 9 if k == 2 else 0
    c.ell(x,82,25,6,LCYAN); c.ell(x,68,20,17,WHITE,BLUE); c.ell(x+3,71,16,13,LCYAN); c.ell(x-2,67,17,15,WHITE)
    c.ell(x,44,14,12.5,WHITE,BLUE); c.ell(x+2.5,46,11,9.5,LCYAN); c.ell(x-1.5,43,11.7,11,WHITE)
    if k == 2: c.line([x+12,42,x+22,30,x+17,17],2.2,BROWN)
    else: c.line([x+12,42,x+25,34],2.2,BROWN); c.line([x+22,36,x+24,29],1.4,BROWN)
    c.line([x-12,43,x-26,36],2.2,BROWN); c.line([x-22,38,x-25,31],1.4,BROWN)
    c.ell(x,25,10.5,10,WHITE,BLUE); c.ell(x+1.5,26.5,8.5,7.8,LCYAN); c.ell(x-1,24.3,8.8,8.6,WHITE)
    c.rnd(x-10,32,x+10,36,2,LGREEN,BLACK); c.poly([x+4,35,x+9,35,x+11,47,x+6,47],LGREEN,BLACK)
    for q in (-6,0,6): c.line([x+q,32.5,x+q,35.5],1.4,WHITE)
    for y in (41,48,60,68): c.ell(x-1,y,1.6,1.6,BLACK)
    for q in (-4,4):
        if k == 1: c.line([x+q-1.8,23,x+q+1.8,23],1.2,BLACK)
        else: c.ell(x+q,23,1.6,2,BLACK)
    c.poly([x-1,25,x-1,28.4,x-12,28],LRED,BLACK,.8)
    c.d.arc(c.b((x-5,23,x+6,32)),30,120,fill=BLACK,width=OS)
    c.rnd(x-11,14-up,x+11,17-up,1.4,BLUE,BLACK); c.rnd(x-7.5,2+(0 if up else 1)-min(up,1),x+7.5,14.6-up if up==0 else 7,1.4,BLUE,BLACK) if up==0 else c.rnd(x-7.5,1.2,x+7.5,6,1.4,BLUE,BLACK)
    if up == 0: c.rect(x-7.5,11,x+7.5,13.6,YELLOW)
    return c.done()

def fir(w, h, seed):
    c = C(w,h); m = w/2; rnd = random.Random(seed)
    c.rnd(m-5,h-18,m+5,h-3,1,BROWN,BLACK); c.ell(m,h-4,w*.36,4,LCYAN); c.rnd(m-5,h-14,m+5,h-4,1,BROWN)
    n = 5
    for i in range(n-1,-1,-1):
        top = 4+i*(h-30)/n; bot = top+(h-22)/n*1.45; hw = w*.14+(w*.34)*(i+.6)/n
        pts = [m,top]; k = 6
        for j in range(k+1):
            x = m+hw-2*hw*j/k; pts += [x, bot-(0 if j%2 else 5)-abs(x-m)*-.05]
        c.poly(pts,GREEN,BLACK)
        for j in range(5):
            x = m+(rnd.random()-.5)*hw*1.1; y = bot-8-rnd.random()*4; c.line([x,y,x+2,y+4],1.4,BLACK if j%2 else CYAN)
        c.poly([m,top, m+hw*.62,top+(bot-top)*.6, m+hw*.3,top+(bot-top)*.52, m+hw*.05,top+(bot-top)*.72, m-hw*.25,top+(bot-top)*.5, m-hw*.64,top+(bot-top)*.66],WHITE)
        c.line([m+hw*.5,top+(bot-top)*.55,m+hw*.12,top+(bot-top)*.2],1.2,LCYAN)
    return c.done()

def flake(n):
    if n == 0: a = np.full((2,2),WHITE)
    elif n == 1: a = np.array([[T,WHITE,WHITE,T],[WHITE]*4,[WHITE]*4,[T,WHITE,WHITE,T]])
    else:
        a = np.full((6,6),T); a[2:4,:] = LCYAN; a[:,2:4] = LCYAN; a[2:4,2:4] = WHITE; a[0,2:4]=a[5,2:4]=WHITE; a[2:4,0]=a[2:4,5]=WHITE
    return a
def twinkle(n):
    a = np.full((10,10),T); r = (1,3,5)[n]
    a[4:6,5-r:5+r] = WHITE; a[5-r:5+r,4:6] = WHITE
    if n == 2: a[4:6,1:3]=a[4:6,7:9]=LCYAN; a[1:3,4:6]=a[7:9,4:6]=LCYAN
    return a
def smoke(n):
    c = C(26,34)
    for i,(x,y,r) in enumerate(((13,30,3),(11,23,4.4),(15,15,5.4),(11,7,6))):
        c.ell(x+(n-1)*(1.6 if i%2 else -1.6),y-n*1.6,r,r*.8,(LGREY,WHITE)[i%2])
    return c.done()

FONT = {'0':'757','1':'','x':''}
GL = {'0':('111','101','101','101','111'),'1':('010','110','010','010','111'),'2':('111','001','111','100','111'),
      '3':('111','001','111','001','111'),'4':('101','101','111','001','001'),'5':('111','100','111','001','111'),
      '+':('000','010','111','010','000'),'-':('000','000','111','000','000'),'s':('011','100','010','001','110'),' ':('00',)*5}
def label(t, col):
    w = sum(2*len(GL[ch][0])+2 for ch in t)+4; w += w & 1; a = np.full((14,w),T); m = np.zeros((14,w),bool); x = 2
    for ch in t:
        for j,r in enumerate(GL[ch]):
            for i,b in enumerate(r):
                if b == '1': m[2+2*j:4+2*j, x+2*i:x+2*i+2] = True
        x += 2*len(GL[ch][0])+2
    for y,x in zip(*np.nonzero(m)): a[max(0,y-1):y+2,max(0,x-1):x+2] = BLACK
    a[m] = col; return a

def logo():
    """eigene Schrift aus dicken Strichen, mit Schnee obenauf"""
    W = {'W':([(0,0,4,30,10,12,16,30,20,0)],27),'i':([(0,12,0,30),(0,3,0,3.1)],7.5),'c':([(13,14,8,11,2,14,0,21,2,27,8,30,13,27)],20),
      'h':([(0,0,0,30),(0,17,5,12,11,13,13,18,13,30)],20),'t':([(4,3,4,25,8,30,12,29),(0,12,11,12)],18.5),
      'e':([(0,21,14,20,12,13,7,11,2,14,0,21,2,27,8,30,13,27)],20.5),'l':([(0,0,0,30)],7.5),
      'w':([(0,12,4,30,9,17,14,30,18,12)],25),'u':([(0,12,0,25,4,30,10,29,13,24),(13,12,13,30)],20.5),'r':([(0,12,0,30),(0,18,4,13,10,12)],16.5),
      'f':([(11,1,6,1,4,6,4,30),(0,13,10,13)],14)}
    word = 'Wichtelwurf'; k = 1.42; total = sum(W[ch][1] for ch in word)*k
    c = C(320,68); x0 = (320-total)/2+4; cols = (LRED,YELLOW,LGREEN,LCYAN)
    paths = []; x = x0
    for i,ch in enumerate(word):
        dy = 13+3*math.sin(i*.9)
        for st in W[ch][0]: paths.append(([v*k+(x if j%2==0 else dy) for j,v in enumerate(st)],cols[i%4]))
        x += W[ch][1]*k
    for p,_ in paths: c.line([v+(2 if j%2==0 else 3) for j,v in enumerate(p)],11,BLACK)
    for p,_ in paths: c.line(p,10.6,BLACK)
    for p,col in paths: c.line(p,7.6,col)
    seen = set()
    for p,_ in paths:
        ys = p[1::2]; top = min(ys); 
        for j in range(0,len(p),2):
            if p[j+1] <= top+2.5 and round(p[j]/6) not in seen:
                seen.add(round(p[j]/6)); c.ell(p[j],p[j+1]-3,5.2,2.6,WHITE); c.ell(p[j]+3,p[j+1]-1.4,2,2.6,WHITE)
    a = c.done(); return a[:,:160], a[:,160:]

# --------------------------------------------------------------- Landschaft
SW, SH = 624, 364
CHIM = [(150,166),(447,160)]                      # Schornsteinoberkante (Mitte, y)
BAYER = np.array([[0,2],[3,1]])
def scene():
    c = C(SW,SH,0); X = np.arange(SW); Y = np.arange(SH)
    # Himmel: Farben mit Rasteruebergaengen
    stops = [(0,BLUE),(74,BLUE),(120,LBLUE),(150,LBLUE),(196,LCYAN),(260,LCYAN)]
    sky = np.zeros((SH,SW),int)
    for y in range(SH):
        for (y0,a),(y1,b) in zip(stops,stops[1:]):
            if y0 <= y < y1 or y1 == 260:
                f = min(1,max(0,(y-y0)/(y1-y0))); lv = round(f*4)
                sky[y] = np.where(BAYER[y%2][X%2] < lv, b, a); 
                if y < y1: break
    KEY = 5                                       # "durchsichtig" fuer den Himmel (Violett)
    c = C(SW,SH,KEY); rnd = random.Random(11)
    for i in range(46):
        x,y = rnd.randrange(8,616), rnd.randrange(4,118); c.rect(x,y,x+1+(i%4==0),y+1+(i%4==0),(WHITE,LCYAN,YELLOW)[i%3])
    c.ell(532,52,31,31,LBLUE); c.ell(532,52,25,25,YELLOW); c.ell(528,49,20,20,WHITE); 
    for a,b,r in ((524,44,4),(538,58,5),(522,60,3),(540,40,2.5)): c.ell(a,b,r,r*.8,YELLOW)
    # ferne Berge
    def mountain(px,py,wl,wr,base=236):
        c.poly([px-wl,base,px-wl*.55,py+(base-py)*.52,px-wl*.4,py+(base-py)*.45,px,py,px+wr*.35,py+(base-py)*.4,px+wr*.5,py+(base-py)*.44,px+wr,base],LBLUE)
        c.poly([px,py,px+wr*.35,py+(base-py)*.4,px+wr*.5,py+(base-py)*.44,px+wr,base,px+wr*.2,base,px+8,py+(base-py)*.55,px+15,py+(base-py)*.36],BLUE)
        z = (base-py)
        c.poly([px,py,px-wl*.3,py+z*.34,px-wl*.2,py+z*.31,px-wl*.13,py+z*.42,px-3,py+z*.3,px+8,py+z*.4,px+15,py+z*.25,px+wr*.3,py+z*.36],WHITE)
        c.poly([px,py,px+4,py+z*.2,px+10,py+z*.34,px+15,py+z*.25,px+wr*.3,py+z*.36],LCYAN)
    mountain(70,84,120,110); mountain(395,72,120,130); mountain(225,56,130,130); mountain(580,92,110,110)
    # Huegel mit Skihang (von rechts oben nach links unten)
    c.poly([0,182,90,172,200,164,330,156,450,144,560,132,624,126,624,300,0,300],WHITE)
    c.line([0,183,90,173,200,165,330,157,450,145,560,133,624,127],1.6,LCYAN)
    for x0,x1,y in ((20,80,200),(250,340,180),(500,570,160),(540,610,190)): c.line([x0,y,x1,y-4],1.4,LCYAN)
    def tree(x,y,h,snow=True):
        c.rect(x-1,y-3,x+1,y+1,BROWN)
        for i in range(3):
            t=y-h+i*h*.26; w=h*(.16+.09*i); c.poly([x,t,x+w,t+h*.44,x-w,t+h*.44],(GREEN,CYAN)[int(x)%2])
            if snow: c.poly([x,t,x+w*.5,t+h*.2,x-w*.6,t+h*.24],WHITE)
    for x,y,h in ((18,207,26),(34,212,34),(52,205,26),(268,186,28),(284,189,36),(302,184,28),(520,176,26),(536,181,34),(610,178,34),(592,172,26)): tree(x,y,h)
    c.poly([0,232,120,222,260,228,400,232,520,224,624,216,624,364,0,364],WHITE)
    c.line([0,232,120,222,260,228,400,232,520,224,624,216],1.6,LCYAN)
    # Haeuser
    def house(x,y,w,h,wall,rh,chim,win,door):
        cx,cy = chim
        c.rect(cx-14,cy,cx+14,cy+44,BLACK); c.rect(cx-13,cy+1,cx+13,cy+44,RED)
        for j in range(5):
            c.rect(cx-13,cy+8+j*7,cx+13,cy+9+j*7,LGREY)
            for i in range(3): c.rect(cx-10+i*9+(j%2)*4,cy+2+j*7,cx-9+i*9+(j%2)*4,cy+8+j*7,LGREY)
        c.rect(cx-17,cy,cx+17,cy+6,BLACK); c.rect(cx-16,cy+1,cx+16,cy+5,LGREY)
        c.rect(x-1,y-1,x+w+1,y+h,BLACK); c.rect(x,y,x+w,y+h,wall)
        for i in range(1,6): c.rect(x,y+i*h/6,x+w,y+i*h/6+1,BLACK if wall==BROWN else BROWN)
        c.poly([x-13,y+3,x+15,y-rh,x+w-15,y-rh,x+w+13,y+3],BROWN,BLACK)
        c.poly([x-15,y-2,x+13,y-rh-6,x+w-13,y-rh-6,x+w+15,y-2,x+w+9,y+3,x+w-8,y-2,x+w*.72,y+4,x+w*.5,y-2,x+w*.3,y+4,x+w*.12,y-2,x-8,y+4],WHITE,LBLUE,.8)
        c.line([x+20,y-rh+4,x+w*.45,y-rh+4],1.4,LCYAN); c.line([x+w*.5,y-rh*.45,x+w*.85,y-rh*.45],1.4,LCYAN)
        for wx in win:
            c.rect(wx-1,y+11,wx+19,y+31,BLACK); c.rect(wx,y+12,wx+18,y+30,YELLOW); c.rect(wx+2,y+14,wx+8,y+20,WHITE)
            c.rect(wx+8.5,y+12,wx+9.5,y+30,BROWN); c.rect(wx,y+20.5,wx+18,y+21.5,BROWN)
            c.rect(wx-7,y+12,wx-1,y+30,BLACK); c.rect(wx-6,y+13,wx-1,y+29,GREEN); c.rect(wx+19,y+12,wx+25,y+30,BLACK); c.rect(wx+19,y+13,wx+24,y+29,GREEN)
            c.rnd(wx-3,y+29,wx+21,y+33,2,WHITE,LBLUE,.7)
        dx = door; c.rnd(dx,y+h-34,dx+20,y+h+6,6,BLACK); c.rnd(dx+1.2,y+h-32.8,dx+18.8,y+h+6,5,LRED); c.rect(dx,y+h,dx+20,y+h+8,WHITE)
        c.ell(dx+10,y+h-21,5,5,GREEN,BLACK); c.ell(dx+10,y+h-21,2.4,2.4,LRED); c.ell(dx+15.5,y+h-12,1.2,1.2,YELLOW)
        c.ell(x+w/2,y+h+2,w*.56,5,WHITE)
        c.line([x+6,y+h+3,x+w*.3,y+h+4],1.4,LCYAN)
    house(98,222,112,52,BROWN,34,CHIM[0],(116,172),142)
    house(372,224,104,48,LGREY,30,CHIM[1],(388,442),415)
    # Lichterseil: Masten und Seil
    for x in (246,362): c.rect(x-2,196,x+2,272,BLACK); c.rect(x-1,197,x+1,272,BROWN); c.rnd(x-4,193,x+4,197,2,WHITE,LBLUE,.7)
    pts = []
    for i in range(0,21):
        t = i/20; pts += [246+116*t, 200+4*16*t*(1-t)]
    c.line(pts,1.2,BLACK)
    # Rodelbahn: von links oben nach rechts unten
    c.poly([0,276,160,274,330,284,500,298,624,304,624,364,0,364],WHITE)
    c.line([0,276,160,274,330,284,500,298,624,304],1.6,LCYAN)
    for d in (30,37): c.line([0,268+d,624,304+d],1.3,LBLUE)
    c.line([0,303,624,339],1.2,LCYAN)
    # Verstecke mit gerader Oberkante: Fass, Schneemauer, Kiste
    x,y = 40,244
    c.ell(x,y+33,22,4,LCYAN); c.rnd(x-17,y,x+17,y+34,5,BROWN,BLACK)
    for q in (-10,-3,4,11): c.line([x+q,y+3,x+q,y+32],.9,BLACK)
    for q in (7,24): c.rect(x-17,y+q,x+17,y+q+3.4,LGREY); c.rect(x-17,y+q+2.6,x+17,y+q+3.4,DGREY)
    c.rect(x-18,y-1,x+18,y+1.6,BLACK); c.rect(x-17,y,x+17,y+1,YELLOW)
    x,y = 316,262
    for j in range(3):
        for i in range(-3+(j==1)*0,3+(j==1)):
            a = x+i*17-(8 if j==1 else 0); b0 = max(a,x-51); b1 = min(a+17,x+51)
            if b1-b0>3: c.rect(b0,y+j*10,b1,y+j*10+10,LBLUE); c.rect(b0+.7,y+j*10+(1 if j==0 else .7),b1-1,y+j*10+9,WHITE); c.rect(b0+3,y+j*10+7,b1-1,y+j*10+9,LCYAN)
    x,y = 520,252
    c.rect(x-23,y,x+23,y+36,BLACK); c.rect(x-22,y+1,x+22,y+35,LGREEN); c.rect(x-22,y+1,x+22,y+7,GREEN); c.rect(x-5,y+1,x+5,y+35,LRED); c.rect(x-22,y+17,x+22,y+23,LRED); c.rect(x-3,y+1,x-1,y+35,WHITE)
    c.ell(x,y+37,26,4,WHITE); c.line([x-22,y+38,x+4,y+39],1.3,LCYAN)
    for a,b,w in ((90,350,50),(210,334,36),(360,352,60),(470,326,30),(20,326,34),(430,346,24)): c.line([a,b,a+w,b+2],1.4,LCYAN)
    for i in range(26):
        a,b = rnd.randrange(620), rnd.randrange(312,360); c.rect(a,b,a+2,b+1,(LCYAN,LBLUE)[i%3==0])
    a = c.done(1.0); a = np.where(a==KEY, sky, a); return a

# ------------------------------------------------------------------ Ausgabe
def enc(a):
    h,w = a.shape; assert w%2==0 and w<=160, w; out = [w,h]
    for r in a:
        runs = []; x = 0
        while x < w:
            n = 1
            while x+n < w and r[x+n]==r[x] and n < 16: n += 1
            runs.append(int(r[x])<<4 | n-1); x += n
        while runs and runs[-1]>>4 == T: runs.pop()
        out += [len(runs)]+runs
    return out
def enc_bg(a):
    rows = []; 
    for r in a:
        segs = []
        for s in range(3):
            x = s*208; e = x+208; o = []
            while x < e:
                best = None; ev = x if x%2==0 else x+1; od = x+1 if x%2==0 else x
                c0 = int(r[ev]) if ev < e else int(r[x]); c1 = int(r[od]) if od < e else int(r[x])
                def ln(c0,c1):
                    n = 0
                    while x+n < e and r[x+n] == (c1 if (x+n)%2 else c0): n += 1
                    return n
                solid = ln(int(r[x]),int(r[x])); alt = ln(c0,c1)
                if alt > solid+2: n, p = alt, c0<<4|c1
                else: n, p = solid, int(r[x])*17
                o += [n,p]; x += n
            segs.append(o)
        rows.append([len(segs[0])//2,len(segs[1])//2]+segs[0]+segs[1]+segs[2])
    return rows

def sprites():
    S = {}
    for f in (0,1): S['FLY%d'%f] = flyer(f)
    for f in (0,1): S['FALL%d'%f] = fall(f)
    for f in (0,1): S['MINI%d'%f] = mini(f)
    for f in (0,1): S['MINIX%d'%f] = mini(f,True)
    for f in (0,1): S['SLED%d'%f] = sled(f)
    for f in range(4): S['ROLL%d'%f] = roll(f)
    for f in (0,1): S['SKI%d'%f] = skier(f)
    for f in range(4): S['SROLL%d'%f] = roll(f,28,.54)
    S['PEEKA'],S['PEEKB'],S['PEEKX'] = peek('a'),peek('b'),peek('hit')
    for f in range(4): S['OWL%d'%f] = owl(f)
    for f in range(3): S['SPLAT%d'%f] = splat(f)
    for f in range(2): S['POP%d'%f] = pop(f)
    for i,d in enumerate((30,24,18,14,10)): S['BALL%d'%i] = ball(d)
    S['LAN0'],S['LAN1'] = lantern(0),lantern(1)
    for f in range(3): S['MAN%d'%f] = snowman(f)
    S['FIRA'],S['FIRB'] = fir(96,142,1),fir(66,96,2)
    for f in range(3): S['FLAKE%d'%f] = flake(f)
    for f in range(3): S['TWK%d'%f] = twinkle(f)
    for f in range(3): S['SMOKE%d'%f] = smoke(f)
    for t in (10,15,20,25,30,40,50,100): S['P%d'%t] = label('+%d'%t,YELLOW if t<100 else LGREEN)
    S['PMINUS'] = label('-25',LRED); S['PTIME'] = label('+5 s',LCYAN)
    S['LOGO0'],S['LOGO1'] = logo()
    return S

def rgb(a): return Image.fromarray(np.array(PAL,dtype=np.uint8)[a])
def main():
    root = Path(__file__).resolve().parent.parent
    S = sprites(); bg = scene(); out = []; size = 0
    def db(v):
        for i in range(0,len(v),24): out.append(' db '+','.join(map(str,v[i:i+24])))
    for i,n in enumerate(S): out.append('%%define SP_%s %d'%(n,i))
    out.append('%%define SPNUM %d'%len(S)); out.append('sprtab:'); out.extend(' dw s_%s'%n for n in S)
    for n,a in S.items():
        e = enc(a); size += len(e); out.append('s_%s:'%n); db(e)
    rows = enc_bg(bg); ids = {}; idx = []; data = []
    for r in rows:
        k = tuple(r)
        if k not in ids: ids[k] = len(ids); data.append(r)
        idx.append(ids[k])
    out.append('bgrows:')
    out.extend(' dw '+','.join('b%d'%i for i in idx[j:j+12]) for j in range(0,SH,12))
    for i,r in enumerate(data): out.append('b%d:'%i); db(r)
    for name,part in (('artdef.inc',[l for l in out if l[0]=='%']),('art.inc',[l for l in out if l[0]!='%'])):
        (root/'app'/name).write_text('; erzeugt von tools/make_art.py\n'+'\n'.join(part)+'\n')
    print('Sprites %d Bytes, Landschaft %d Bytes'%(size,sum(map(len,data))+2*SH))
    sheet = np.full((560,800),LBLUE); x=y=m=0
    for n,a in S.items():
        h,w = a.shape
        if x+w > 800: x=0; y+=m+2; m=0
        t = sheet[y:y+h,x:x+w]; t[:] = np.where(a==T,t,a)[:t.shape[0],:t.shape[1]]; x+=w+4; m=max(m,h)
    (root/'out').mkdir(exist_ok=True)
    rgb(sheet).resize((1600,1120),0).save(root/'out/sheet.png'); rgb(bg).save(root/'out/scene.png')
if __name__ == '__main__': main()
