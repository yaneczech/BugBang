"""Synthesises every sound and music loop of the game.
Run: Blender --background --factory-startup --python game/source/build_audio.py
Everything is generated from oscillators and noise, so there are no licences to track."""
import os, wave
import numpy as np
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def t(sec): return np.arange(int(sec * SR)) / SR
def env(x, attack, decay): return np.minimum(1, x / max(attack, 1e-4)) * np.exp(-x / decay)
def band(sig, lo, hi):
    n = len(sig); f = np.fft.rfftfreq(n, 1 / SR); s = np.fft.rfft(sig)
    s *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(s, n)
def noise(sec, lo=20, hi=20000):
    x = band(rng.standard_normal(int(sec * SR)), lo, hi); return x / (np.std(x) + 1e-9) * 0.3
def sweep(sec, a, b, curve=1.0):
    x = t(sec); f = a * (b / a) ** ((x / sec) ** curve); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def room(sig, sec=0.5, wet=0.2, hi=6000):
    out = np.concatenate([sig, np.zeros(int(sec * SR))]); n = len(out)
    x = t(sec); ir = band(rng.standard_normal(len(x)) * np.exp(-x * 6 / sec), 150, hi)
    ir /= np.sqrt(np.sum(ir ** 2)); size = n + len(ir)
    return out + wet * np.fft.irfft(np.fft.rfft(out, size) * np.fft.rfft(ir, size), size)[:n]
def at(base, sig, sec, gain=1.0):
    i = int(sec * SR); need = i + len(sig)
    if need > len(base): base = np.concatenate([base, np.zeros(need - len(base))])
    base[i:need] += sig * gain; return base
def save(name, sig, peak=0.85):
    sig = np.asarray(sig, float)
    if sig.ndim == 1:
        cut = min(len(sig), 400); sig[-cut:] *= np.linspace(1, 0, cut)
    sig = np.tanh(sig / np.max(np.abs(sig)) * 1.25) / np.tanh(1.25) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1 if sig.ndim == 1 else 2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((sig * 32767).astype("<i2").tobytes())

def bar(f, sec=0.9, bright=1.0):              # struck wood / tin bar
    x = t(sec)
    return (np.sin(2*np.pi*f*x) * env(x, .001, .28) + bright*.35*np.sin(2*np.pi*f*3.93*x) * env(x, .001, .07)
            + bright*.16*np.sin(2*np.pi*f*9.3*x) * env(x, .001, .025))
def tin(f, sec=0.6):                          # enamelled shell
    x = t(sec); return sum(np.sin(2*np.pi*f*r*x + r) * env(x, .0008, d) * g for r, d, g in
        [(1, .10, 1), (1.51, .13, .7), (2.33, .09, .6), (3.17, .07, .5), (4.71, .05, .35), (6.9, .03, .25)])
def thump(sec, a, b, d): x = t(sec); return sweep(sec, a, b, .35) * env(x, .002, d)

def effects():
    x = t(.05); save("hover", bar(1250, .09, .4) * .5, .3)
    save("click", at(bar(700, .16), noise(.012, 2000, 9000), 0, .6), .6)
    save("select", at(bar(620, .3), bar(930, .4), .055), .6)
    save("deny", at(tin(170, .25), tin(150, .3), .09), .5)
    save("undo", at(at(bar(930, .2), bar(740, .2), .06), bar(560, .3), .12), .55)
    save("turn", room(at(at(thump(.5, 190, 70, .16), tin(330, .5), .0, .35), bar(495, .6), .08, .5), .5, .3), .75)
    save("step", noise(.05, 900, 5000) * env(t(.05), .001, .010) + .25 * thump(.05, 300, 140, .012), .5)
    x = t(.34); save("whoosh", (noise(.34, 300, 1600) * np.sin(np.pi * x/.34)**2 + .5*noise(.34, 1500, 6000) * np.sin(np.pi * np.minimum(1, x/.24))**4), .6)
    x = t(.75); save("steam", noise(.75, 1500, 11000) * env(x, .012, .22) + .6*noise(.75, 200, 900) * env(x, .004, .09), .75)
    x = t(.4); save("lob", thump(.4, 160, 420, .13) + .5 * noise(.4, 500, 3000) * env(x, .003, .05), .65)
    x = t(1.3); boom = 1.5*thump(1.3, 150, 34, .32) + 1.3*noise(1.3, 40, 700)*env(x, .002, .25) + .7*noise(1.3, 900, 9000)*env(x, .001, .07)
    for i in range(16): boom = at(boom, noise(.02, 1500, 7000) * env(t(.02), .001, .005), .15 + rng.random()*.8, .5*rng.random())
    save("boom", room(boom, .9, .35), .95)
    x = t(.45); save("scrape", noise(.45, 400, 3200) * (0.55 + .45*np.sign(np.sin(2*np.pi*46*x))) * np.sin(np.pi*x/.45), .55)
    x = t(.3); save("thud", 1.3*thump(.3, 170, 55, .08) + .6*noise(.3, 150, 1600)*env(x, .001, .03), .8)
    x = t(.8); save("tunnel", room((noise(.8, 120, 700)*np.sin(np.pi*x/.8)**2 + .6*sweep(.8, 260, 80)*np.sin(np.pi*x/.8)**2), .6, .6, 1500), .7)
    save("bump", room(at(1.2*thump(.35, 210, 60, .09), tin(410, .4), 0, .55), .3, .15), .85)
    x = t(.22); save("hit", at(tin(520, .35)*.8, noise(.05, 1200, 9000)*env(t(.05), .0005, .012), 0, 1.4) + .7*np.pad(thump(.2, 240, 90, .05), (0, int(.35*SR)-int(.2*SR))), .8)
    x = t(1.0); spl = noise(1.0, 350, 4500)*env(x, .008, .2) + .7*thump(1.0, 300, 90, .1)
    for i in range(14): f = 500 + rng.random()*1300; spl = at(spl, sweep(.07, f, f*1.7)*env(t(.07), .003, .022), .1 + rng.random()*.6, .35)
    save("splash", spl, .8)
    crunch = 1.0*thump(.5, 200, 60, .08)
    for i in range(26): crunch = at(crunch, noise(.03, 700, 8000)*env(t(.03), .0005, .007), (rng.random()**2)*.26, .5+rng.random()*1.2)
    save("crunch", at(crunch, tin(290, .5), 0, .4), .85)
    x = t(.9); fire = noise(.9, 200, 1800)*np.minimum(1, x/.10)*np.exp(-x/.28)
    for i in range(12): fire = at(fire, noise(.012, 2500, 9000), .1 + rng.random()*.6, .7*rng.random())
    save("ignite", fire, .7)
    save("block", room(at(tin(760, .7), tin(1130, .6), 0, .5), .4, .2), .75)
    save("chain", room(at(bar(784, .5), bar(1175, .7), .07), .5, .25), .65)
    dig = np.zeros(int(.7*SR))
    for i in range(22): dig = at(dig, noise(.05, 200, 2200)*env(t(.05), .001, .014), rng.random()*.5, .4+rng.random())
    save("emerge", at(dig, thump(.4, 90, 210, .15), .25, 1.2), .75)
    x = t(1.4); brass = sum(np.sin(2*np.pi*f*k*x + k)/k**1.2 for f in (110, 165, 220.6, 277) for k in range(1, 9))
    save("ult", room(at(.10*brass*np.minimum(1, x/.05)*np.exp(-x/.5), 1.2*thump(.9, 180, 38, .25), .0), .9, .35), .9)
    x = t(.5); f = 185 + 16*np.sin(2*np.pi*7*x); ph = 2*np.pi*np.cumsum(f)/SR
    save("buzz", band(sum(np.sin(ph*k)/k for k in range(1, 14)), 200, 3500)*np.sin(np.pi*x/.5), .5)
    x = t(.3); save("slash", noise(.3, 2500, 12000)*np.exp(-((x-.07)/.035)**2) + .7*np.pad(tin(980, .3), (int(.08*SR), 0))[:len(x)], .7)
    x = t(.3); save("spit", noise(.3, 500, 4000)*env(x, .003, .04) + .7*thump(.3, 700, 180, .06), .6)
    def tune(seq, step, inst=bar, base=293.66):
        out = np.zeros(10)
        for i, notes in enumerate(seq):
            for n in notes: out = at(out, inst(base*2**(n/12), 1.4), i*step, .8)
        return out
    win = tune([[0, 7], [4], [7, 12], [], [12, 16, 19], [], [12, 16, 19, 24]], .115)
    save("win", room(at(win, thump(.6, 160, 50, .18), .46, 1.1), 1.2, .35), .85)
    save("lose", room(at(tune([[0, 7], [], [-2, 5], [], [-4, 3], [], [-9, -5, 0]], .19, bar, 220), thump(.9, 110, 34, .3), 1.14, 1.4), 1.4, .4), .8)
    save("reward", room(tune([[0], [4], [7], [11], [14, 19]], .07, bar, 587.3), .9, .35), .65)
    ratchet = np.zeros(10)
    for i in range(5): ratchet = at(ratchet, noise(.02, 1800, 9000)*env(t(.02), .0005, .004) , i*.05, 1.0)
    save("equip", room(at(ratchet, tin(640, .5), .27, .9), .3, .2), .7)

def ambience():
    n = 24*SR; out = np.zeros((n, 2)); f = np.fft.rfftfreq(n, 1/SR); x = np.arange(n)/SR
    for ch in range(2):                       # wind: circular filtering keeps the loop seamless
        s = np.fft.rfft(rng.standard_normal(n))*np.exp(-((np.log(np.maximum(f, 1)/420))/.8)**2)
        w = np.fft.irfft(s, n); out[:, ch] += w/np.std(w)*.05*(1+.5*np.sin(2*np.pi*x*(2+ch)/24))
    def put(sig, sec, pan, g):
        i = (int(sec*SR)+np.arange(len(sig))) % n
        out[i, 0] += sig*g*np.sqrt(1-pan); out[i, 1] += sig*g*np.sqrt(pan)
    for c, (f0, pan) in enumerate([(4300, .2), (3850, .85), (5100, .6)]):   # crickets
        s = rng.random()
        while s < 23.5:
            for p in range(int(rng.integers(3, 6))): put(np.sin(2*np.pi*f0*t(.028))*np.sin(np.pi*t(.028)/.028)**2, s+p*.045, pan, .035)
            s += .7+rng.random()*(1.6+c)
    for i in range(11):                       # birds far away
        s, f0, pan = rng.random()*22, 2300+rng.random()*1700, rng.random()
        for p in range(int(rng.integers(2, 6))):
            d = .07+rng.random()*.07; put(sweep(d, f0*(1+.3*rng.random()), f0*(.8+.5*rng.random()))*np.sin(np.pi*t(d)/d)**2, s+p*.14, pan, .03)
    save("ambience", out, .55)

class Song:
    def __init__(self, bpm, bars, beats=4):
        self.beat = 60/bpm; self.n = int(round(bars*beats*self.beat*SR)); self.dry = np.zeros((self.n, 2)); self.wet = np.zeros((self.n, 2)); self.cache = {}
    def put(self, sig, beat, gain=.5, pan=.5, send=.3):
        i = (int(round((beat*self.beat+rng.normal(0, .003))*SR))+np.arange(len(sig))) % self.n
        both = np.stack([sig*np.sqrt(1-pan), sig*np.sqrt(pan)], 1)*gain
        self.dry[i] += both; self.wet[i] += both*send
    def note(self, kind, midi, sec=1.0):
        key = (kind, midi, round(sec, 3))
        if key in self.cache: return self.cache[key]
        f = 440*2**((midi-69)/12); x = t(sec)
        if kind == "bar": s = bar(f, sec)
        elif kind == "pluck": s = sum(np.sin(2*np.pi*f*k*np.sqrt(1+.0004*k*k)*x)*np.exp(-x*(2.2+k*1.5))*abs(np.sin(k*np.pi*.22))/k for k in range(1, 15))*np.minimum(1, x/.002)*1.6
        elif kind == "bass": s = sum(np.sin(2*np.pi*f*k*x)*np.exp(-x*(2.0+k*2.2))/k**1.1 for k in range(1, 9))*np.minimum(1, x/.004)
        elif kind == "pad":
            s = sum(np.sin(2*np.pi*f*k*d*x+k*d*9)/k**1.7 for k in range(1, 9) for d in (.996, 1, 1.0045))
            s = s/3*np.minimum(1, x/(sec*.3))*np.minimum(1, (sec-x)/(sec*.3))
        elif kind == "brass":
            s = sum(np.sin(2*np.pi*f*k*d*x+k)*(1-np.exp(-x*22/k))/k**1.05 for k in range(1, 12) for d in (.998, 1.003))
            s = s/2*np.minimum(1, (sec-x)/.05)*np.exp(-x*1.2)
        elif kind == "reed":
            v = f*(1+.004*np.sin(2*np.pi*5.2*x)*np.minimum(1, x/.3)); ph = 2*np.pi*np.cumsum(v)/SR
            s = sum(np.sin(ph*k)/k**1.3 for k in (1, 3, 5, 7, 2))*np.minimum(1, x/.04)*np.minimum(1, (sec-x)/.08)*.6
        self.cache[key] = s; return s
    def finish(self, name, sec=1.6, wet=.5):
        x = t(sec); size = self.n
        for ch in range(2):
            ir = np.zeros(size); h = band(rng.standard_normal(len(x))*np.exp(-x*5/sec), 200, 5200); ir[:len(x)] = h/np.sqrt(np.sum(h**2))
            self.dry[:, ch] += wet*np.fft.irfft(np.fft.rfft(self.wet[:, ch])*np.fft.rfft(ir), size)
        save(name, self.dry, .8)

def shaker(d=.03): return noise(.09, 5000, 14000)*env(t(.09), .006, d)
KICK = lambda: 1.2*thump(.4, 150, 46, .13)+.2*np.pad(noise(.02, 800, 4000), (0, int(.4*SR)-int(.02*SR)))
def tom(f): return thump(.45, f*1.6, f, .14)+.15*noise(.45, 300, 2500)*env(t(.45), .001, .03)
def clack(): return bar(1050, .12)*.5+noise(.12, 1500, 7000)*env(t(.12), .0005, .014)
def snare(): return .8*thump(.25, 260, 160, .05)+noise(.25, 900, 9000)*env(t(.25), .001, .06)

def menu():
    s = Song(88, 16)                          # lazy afternoon in the workshop, D dorian
    chords = [(38, [62, 65, 69, 72]), (43, [62, 67, 71, 74]), (38, [62, 65, 69, 76]), (36, [60, 64, 67, 74]),
              (41, [60, 65, 69, 72]), (43, [59, 62, 67, 71]), (38, [62, 65, 69, 72]), (45, [61, 64, 69, 72])]
    tune = [(0, 74, 1), (1.5, 77, .5), (2, 76, 1), (3, 72, 1), (4, 74, 1.5), (6, 71, 1), (7, 67, 1), (8, 69, 1), (9.5, 72, .5), (10, 74, 1), (11, 76, 1), (12, 72, 2.5),
            (16, 77, 1), (17.5, 76, .5), (18, 72, 1), (19, 69, 1), (20, 71, 1.5), (22, 74, 1), (23, 71, 1), (24, 74, 1), (25.5, 69, .5), (26, 72, 1), (27, 74, 1), (28, 73, 2.5)]
    kick, sh, ck = KICK(), shaker(), clack()
    for b in range(16):
        root, ch = chords[b % 8]; o = b*4
        for n in ch[:3]: s.put(s.note("pad", n, 4*s.beat*1.25), o-.3, .045, .35+.1*(n % 4), .7)
        for q, n in ((0, root), (1.5, root+7), (2.5, root+12), (3.5, root+7)): s.put(s.note("bass", n, 1.1), o+q, .42, .5, .05)
        for i, k in enumerate((0, 2, 1, 3, 2, 1, 3, 2)): s.put(s.note("pluck", ch[k], 1.4), o+i*.5+(.06 if i % 2 else 0), .16+.05*(i % 4 == 0), .28, .4)
        for i in range(8): s.put(sh, o+i*.5+(.07 if i % 2 else 0), .10 if i % 2 else .05, .72, .1)
        s.put(kick, o, .34, .5, .03); s.put(kick, o+2.5, .22, .5, .03); s.put(ck, o+1, .15, .6, .35); s.put(ck, o+3, .17, .6, .35)
    for rep in range(2):
        for q, n, d in tune:
            s.put(s.note("bar", n+(12 if rep else 0), 1.3), rep*32+q, .24 if not rep else .17, .62, .55)
            if rep: s.put(s.note("reed", n, d*s.beat*.95), rep*32+q, .10, .42, .6)
    s.finish("music_menu")

def battle(name, bpm, boss):
    s = Song(bpm, 16)
    roots = [40, 40, 43, 41, 40, 40, 45, 47] if not boss else [36, 36, 37, 36, 39, 39, 37, 43]
    third = {40: 3, 43: 4, 41: 4, 45: 3, 47: 4, 36: 3, 37: 4, 39: 4}
    riff = [0, None, 0, 7, None, 0, 10, 7] if not boss else [0, 0, None, 1, 0, None, 7, 6]
    kick, sn, sh, ck = KICK(), snare(), shaker(.02), clack(); toms = [tom(f) for f in (82, 108, 140)]
    for b in range(16):
        r = roots[b % 8]; o = b*4; full = b % 16 >= 4; tri = [0, third[r], 7]
        for half in range(2):
            for i, d in enumerate(riff):
                if d is not None: s.put(s.note("bass", r+d, .5), o+half*2+i*.25, .5 if i == 0 else .34, .5, .04)
        for q in ((0, .75, 2, 2.75) if not boss else (0, .75, 1.5, 2, 2.75, 3.5)): s.put(kick, o+q, .5, .5, .03)
        for q in (1, 3): s.put(sn, o+q, .27, .52, .25)
        for i in range(16): s.put(sh, o+i*.25, (.11, .04, .07, .05)[i % 4], .7, .08)
        for q in (.5, 1.75, 3.25): s.put(ck, o+q, .12, .3, .3)
        if b % 4 == 3:
            for i in range(6): s.put(toms[2-i//2], o+2.5+i*.25, .4, .25+.1*i, .3)
        if boss: 
            for q in (0, 1.5, 3): s.put(toms[0], o+q, .5, .4, .3)
        for i in range(8):
            n = r+24+(tri*2)[[0, 2, 1, 2, 0, 1, 2, 1][i]]
            s.put(s.note("pluck", n, .6), o+i*.5+.25*(i % 3 == 1), .15, .25 if i % 2 else .75, .35)
        for n in tri: s.put(s.note("pad", r+12+n, 4*s.beat*1.2), o-.2, .05 if not boss else .075, .3+.06*n, .6)
        if full:
            for q in ((0, 1.5) if b % 2 == 0 else (0, .75, 1.5, 2.5)):
                for n in tri: s.put(s.note("brass", r+12+n, .42 if q else .8), o+q, .075 if not boss else .11, .4+.03*n, .4)
    lead = [(0, 76, 1), (1, 79, .5), (1.5, 78, .5), (2, 76, 1), (3, 71, 1), (4, 74, 1.5), (5.5, 76, .5), (6, 71, 2), (8, 79, 1), (9, 83, .5), (9.5, 81, .5), (10, 79, 1), (11, 74, 1), (12, 77, 1), (13, 76, 1), (14, 72, 1), (15, 69, 1),
            (16, 76, 1), (17, 79, .5), (17.5, 78, .5), (18, 76, 1), (19, 83, 1), (20, 81, 1.5), (21.5, 79, .5), (22, 76, 2), (24, 84, 1), (25, 81, 1), (26, 76, 1), (27, 81, 1), (28, 83, 1.5), (29.5, 78, .5), (30, 75, 2)]
    if boss: lead = [(0, 72, 1.5), (1.5, 73, .5), (2, 72, 1), (3, 67, 1), (4, 72, 1), (5, 75, 1), (6, 73, 1), (7, 72, 1), (8, 77, 1.5), (9.5, 80, .5), (10, 77, 1), (11, 73, 1), (12, 72, 3),
            (16, 75, 1.5), (17.5, 79, .5), (18, 82, 1), (19, 79, 1), (20, 75, 2), (22, 73, 1), (23, 75, 1), (24, 80, 1), (25, 77, 1), (26, 73, 1), (27, 77, 1), (28, 79, 1), (29, 74, 1), (30, 71, 2)]
    for q, n, d in lead:
        s.put(s.note("bar", n, 1.0), 32+q, .24, .6, .45); s.put(s.note("reed", n-(12 if boss else 0), d*s.beat*.92), 32+q, .13, .42, .5)
        if q < 16 and not boss: s.put(s.note("bar", n+12, .8), 16+q, .12, .7, .6)
    s.finish(name, 1.2, .4)

only = os.environ.get("ONLY", "fx,ambience,menu,battle,boss").split(",")
if "fx" in only: effects()
if "ambience" in only: ambience()
if "menu" in only: menu()
if "battle" in only: battle("music_battle", 118, False)
if "boss" in only: battle("music_boss", 136, True)
print("AUDIO DONE", ",".join(only))
