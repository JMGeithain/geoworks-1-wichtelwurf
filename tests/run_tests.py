"""python3 tests/run_tests.py spiel.bin spiel.map ausgabeordner
Spielt Wichtelwurf in einem 8086-Emulator: ganze Runden mit einem Bot, der
vorhaelt; Teilbilder gegen vollstaendiges Neuzeichnen; Punkte, Serie, Eule,
Laternen, Schneemann, Nachfuellen, Pause, Bestenliste, Fenstergroessen, Ton."""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from emu import *
BIN, MAP, OUT = sys.argv[1:4]; os.makedirs(OUT, exist_ok=True)
TITLE, PLAY, OVER, PAUSE = range(4)
FLY, MINI, SLED, SKI, PEEK, OWL = range(1, 7)
SIZE = {FLY: (44, 86), MINI: (26, 46), SLED: (70, 54), SKI: (36, 38), PEEK: (44, 46), OWL: (60, 46)}
BASE = {FLY: 10, MINI: 25, SLED: 15, SKI: 25, PEEK: 20}

def new(vw=630, vh=417, files=None, seed=None, watch=False):
    e = Emu(BIN, MAP, vw, vh, watch); e.files = {} if files is None else files
    if seed: e.slept = seed; e.bios()
    e.draw(); assert e.b('running') == 1 and e.posted == 1 and e.b('mode') == TITLE; return e

def same_as_full(e, what):
    """das schrittweise gezeichnete Bild = alles neu gezeichnet"""
    a = e.img.copy(); e.draw(); assert a.tobytes() == e.img.tobytes(), what

def put(e, i, **kw):
    off = {'type': (0, 1), 'st': (1, 1), 'x': (2, 2), 'y': (4, 2), 'vx': (6, 2), 't': (10, 2), 'spr': (12, 1), 'q': (20, 2), 'p': (18, 2)}
    for k, v in kw.items():
        o, n = off[k]; e.mu.mem_write(CS * 16 + e.sym['slots'] + i * 32 + o, (v & (1 << 8 * n) - 1).to_bytes(n, 'little'))

def at(e, x, y):
    s = e.w('scale'); ox, oy = e.w('ox0'), e.w('oy0'); oy -= 65536 * (oy > 32767); e.click(ox + x * s + s // 2, oy + y * s + s // 2)

def bot(e, rng, miss=.15, lanterns=False):
    """eine Runde; hoechstens alle 8 Schritte ein Wurf"""
    owls = 0; checks = 0; n = 0
    while e.b('mode') == PLAY:
        if e.w('ammo') == 0 and e.w('reloadt') == 0: e.key(32)
        c = [s for s in e.slots()[11:20] if s['type'] and s['st'] == 1 and s['type'] != OWL and s['t'] > 6]
        if c and e.w('reloadt') == 0:
            s = rng.choice(c); w, h = SIZE[s['type']]
            x = s['x'] / 16 + w / 2 + (s['vx'] / 16 * 6 if s['type'] != PEEK else 0); y = s['y'] / 16 + h * (.3 if s['type'] == PEEK else .6)
            if rng.random() < miss: x += 60
            if 0 <= x < 624 and 0 <= y < 364: at(e, int(x), int(y))
        e.step(rng.randrange(4, 9)); n += 1
        if n % 25 == 0: same_as_full(e, n); checks += 1
    return checks

files = {}; rng = random.Random(4); allscores = []
for r in range(7):
    e = new(files=files, seed=1000 * r + 7, watch=r == 6) if r % 3 == 0 else e
    e.step(20)
    e.key(ord('n')) ; assert e.b('mode') == PLAY and e.w('score') == 0
    c = bot(e, rng, miss=(.1, .5, .9, .2, .3, .6, 0)[r]); assert e.b('mode') == OVER
    allscores.append(e.w('score')); e.step(3); same_as_full(e, 'over')
    top = sorted([s for s in allscores if s], reverse=True)[:5]
    got = [int.from_bytes(files['WICHTEL.SAV' if b'WICHTEL.SAV' in open(BIN,'rb').read() else 'WICHTEEN.SAV'][2 + 2 * i:4 + 2 * i], 'little') for i in range(5)]
    assert got == top + [0] * (5 - len(top)), (got, top)
    print('Runde %d: %4d Punkte, %d Treffer mit %d Baellen, beste Serie %d, Platz %d, %d Bildvergleiche' % (r + 1, e.w('score'), e.w('hits'), e.w('thrown'), e.w('bestserie'), e.b('place'), c), flush=True)
    if r == 0: e.img.save(OUT + '/ende.png')
# versehentlicher Klick beendet die Tafel nicht sofort
e.ww('overt', 3); at(e, 300, 50); assert e.b('mode') == OVER
e.step(20); at(e, 300, 50); assert e.b('mode') == PLAY

def quiet(e):
    """Runde ohne neue Wichtel"""
    e.key(ord('n')); e.step(1); e.ww('spawnt', 30000)
    for i in range(11, 20): put(e, i, type=0, spr=255)
# Punkte, Serie, Eule
e = new(); quiet(e); score = 0
for k, t in enumerate([FLY, SLED, MINI, SKI, FLY, SLED, FLY, OWL, FLY]):
    i = 11 if t in (MINI, SKI) else 14
    put(e, i, type=t, st=1, x=200 * 16, y=60 * 16, q=60 * 16, vx=0, t=0, spr=0); e.step(1)
    s = e.slots()[i]; at(e, s['x'] // 16 + SIZE[t][0] // 2, s['y'] // 16 + SIZE[t][1] // 2); e.step(7)
    if t == OWL: score -= 25; assert e.w('serie') == 0
    else: score += BASE[t] * (2 if 4 <= k < 7 else 1)
    assert e.w('score') == score, (k, t, score, e.w('score'))
    put(e, i, type=0, spr=255)
    if e.w('ammo') == 0: e.key(32); e.step(20); assert e.w('ammo') == 6
at(e, 300, 40); e.step(7); assert e.w('serie') == 0 and e.w('score') == score
# leer: Klick fuellt nach
e.key(32); e.step(20); assert e.w('ammo') == 6
for _ in range(7): at(e, 300, 40); e.step(3)
assert e.w('reloadt') > 0; e.step(20); assert e.w('ammo') == 6
# Laternen und Schneemann
for i in range(5):
    x = (249, 272, 295, 318, 341)[i] + 9; at(e, x, (205, 212, 215, 212, 205)[i] + 12); e.step(8)
assert e.w('score') == score + 100 and e.w('lanbonus') > 0; e.img.save(OUT + '/laternen.png')
e.step(60); assert all(s['st'] == 0 for s in e.slots()[6:11])
e.key(32); e.step(20); t0 = e.w('timeleft'); at(e, 221, 330); e.step(7); assert e.w('timeleft') == t0 + 91 - 7, (t0, e.w('timeleft'))
e.img.save(OUT + '/schneemann.png'); same_as_full(e, 'man')
t0 = e.w('timeleft'); at(e, 221, 330); e.step(7); assert e.w('timeleft') == t0 - 7
# Pause haelt die Zeit an
e.key(ord('p')); e.tick(5); t0 = e.w('timeleft'); e.tick(200); assert e.b('mode') == PAUSE and e.w('timeleft') == t0
e.img.save(OUT + '/pause.png'); e.key(ord('p')); e.step(2); assert e.b('mode') == PLAY; same_as_full(e, 'pause')
# Ton: Lautsprecher schweigt nach dem Ende der Folge, beim Schliessen, ohne Ton
def speaker(e): return [v & 3 for p, v in e.ports if p == 0x61][-1]
e.key(ord('n')); e.step(2); assert speaker(e) == 3
e.call('vis_closed'); assert speaker(e) == 0; p = e.posted; e.tick(); assert e.posted == p and e.b('running') == 0
e.draw(); assert e.b('running') == 1
e.key(ord('t')); assert e.b('soundon') == 0; n = len(e.ports); e.key(ord('n')); e.step(30); assert len(e.ports) == n
e.call('m_snow'); e.step(2); assert all(s['spr'] == 255 for s in e.slots()[37:47])
f = e.files; e2 = new(files=f); assert e2.b('soundon') == 0 and e2.b('snowon') == 0
e.call('m_clear'); assert e.w('scores') == 0; e.call('m_list'); e.step(2); assert e.b('mode') == TITLE
# Fenstergroessen
for vw, vh in ((630, 417), (790, 537), (1270, 960), (1910, 1000), (200, 120)):
    e = new(vw, vh); e.img.save(OUT + '/titel_%d.png' % vw); e.step(10); same_as_full(e, vw)
    e.key(ord('n')); e.step(150); same_as_full(e, vw); e.img.save(OUT + '/spiel_%d.png' % vw)
# Texte passen in Tafel und Leiste
e = new(); e.ww('score', 1234)
for i in range(5): e.mu.mem_write(CS * 16 + e.sym['scores'] + 2 * i, (1888).to_bytes(2, 'little'))
e.texts.clear()
for m in range(4): e.mu.mem_write(CS * 16 + e.sym['mode'], bytes([m])); e.mu.mem_write(CS * 16 + e.sym['panelon'], b'\1'); e.draw()
for x0, y, x1, t in e.texts:
    if y < 364 + 8: assert x0 >= 155 + 6 and x1 <= 475 - 4, (t, x0, x1)
    else: assert x1 <= 627, (t, x1)
print('alles in Ordnung')
