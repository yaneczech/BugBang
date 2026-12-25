"""Cuts the filmed shots into the teaser and mixes its sound. Needs numpy (the Python inside Blender has it).
python build.py <folder with shots> <encoder> <out.mp4> <width> <height> <bits per second>"""
import json, os, re, subprocess, sys, wave
import numpy as np

FILM, ENCODER, OUT, W, H, BITS = sys.argv[1:7]
FPS, SR = 60, 44100
plan = json.load(open("game/source/teaser/plan.json"))

def start(shot): return int(re.search(r"MARK (\d+) in", open(f"{FILM}/{shot}/log.txt").read()).group(1))
def load(path):
    with wave.open(path) as w:
        size, ch, rate = w.getsampwidth(), w.getnchannels(), w.getframerate()
        a = np.frombuffer(w.readframes(w.getnframes()), "<i2" if size == 2 else "<i4").reshape(-1, ch)[:, :2]/(32768 if size == 2 else 2**31)
    if ch == 1: a = np.repeat(a, 2, 1)
    if rate == SR: return a
    t = np.arange(int(len(a)*SR/rate))*rate/SR
    return np.stack([np.interp(t, np.arange(len(a)), a[:, i]) for i in (0, 1)], 1)

cuts, now, drop = [], 0.0, 0.0
for one in plan["cuts"]:
    if one.get("drop"): drop = now
    a, b = round(now*FPS), round((now+one["beats"]*plan["beat"])*FPS)
    cuts.append((one["shot"], start(one["shot"]), a, b)); now += one["beats"]*plan["beat"]
finale = round(now*FPS); total = finale+round(plan["end"]*FPS)
cuts.append(("title", start("title"), finale, total))
files = [f"{FILM}/{shot}/f{first+i:08d}.png" for shot, first, a, b in cuts for i in range(b-a)]
gone = [f for f in files if not os.path.exists(f)]
if gone: sys.exit(f"missing {len(gone)} frames, first {gone[0]}")

mix = np.zeros((round(total/FPS*SR), 2))
def lay(a, at, gain=1.0, into=.012, out=.04):
    i = round(at*SR); a = a[:len(mix)-i]*gain
    for k, sec in ((0, into), (1, out)):
        m = min(len(a), int(sec*SR)); ramp = np.linspace(0, 1, m)[:, None]
        if m == 0: continue
        if k == 0: a[:m] *= ramp
        else: a[len(a)-m:] *= ramp[::-1]
    mix[i:i+len(a)] += a
def part(a, at, sec): return a[round(at*SR):round((at+sec)*SR)]
for shot, first, a, b in cuts: lay(part(load(f"{FILM}/{shot}/f.wav"), first/FPS, (b-a)/FPS+.05), a/FPS, 1.0, .012, .05)
A = "game/assets/audio/"
lay(part(load(A+"ambience.wav"), 2, drop+.3), 0, .7, 1.0, .3)
lay(part(load(A+"music_boss.wav"), 0, now-drop+.02), drop, .6, .002, .02)
lay(load(A+"ult.wav"), drop-.05, .5)
lay(load(A+"boom.wav"), now, .9, .001)
lay(part(load(A+"music_menu.wav"), 0, plan["end"]-.3), now+.3, .7, .4, 1.4)
print("drop %.2f, end of the fight %.2f, whole %.2f s, peak %.2f" % (drop, now, total/FPS, np.abs(mix).max()))
mix = np.tanh(mix*1.05)*.93
with wave.open(OUT+".wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix*32767).astype("<i2").tobytes())
code = subprocess.run([ENCODER, OUT, OUT+".wav", W, H, str(FPS), BITS], input="\n".join(files)+"\n", text=True).returncode
os.remove(OUT+".wav"); sys.exit(code)
