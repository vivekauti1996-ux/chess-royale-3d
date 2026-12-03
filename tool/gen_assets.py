"""Generates the sound effects, music loop and launcher icons (pure Python + numpy + PIL)."""
import math, wave, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
RES = os.path.join(os.path.dirname(__file__), '..', 'android', 'app', 'src', 'main', 'res')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(x, a=0.002, d=0.1):
    return np.minimum(1, x / a) * np.exp(-x / d)
def lowpass(x, k):
    c = np.cumsum(np.insert(x, 0, 0)); y = (c[k:] - c[:-k]) / k
    return np.concatenate([np.zeros(k - 1), y])
def tock(freq=190, d=0.07, noise=0.5, vol=1.0, dur=0.2):
    x = t(dur)
    n = lowpass(rng.standard_normal(len(x)), 6) * env(x, 0.0005, 0.012) * noise
    s = np.sin(2 * np.pi * freq * x) * env(x, 0.001, d)
    s2 = np.sin(2 * np.pi * freq * 2.7 * x) * env(x, 0.001, d * 0.4) * 0.35
    return (s + s2 + n) * vol
def bell(freq, dur=0.6, d=0.25, vol=1.0):
    x = t(dur)
    return sum(a * np.sin(2 * np.pi * freq * m * x) * env(x, 0.003, d / m) for m, a in [(1, 1), (2.01, .5), (3.02, .25), (4.2, .12)]) * vol * 0.5
def pad(f, x, vol=1.0):
    return sum(np.sin(2 * np.pi * f * m * x + p) * a for m, a, p in [(1, 1, 0), (1.003, .6, 1), (.997, .6, 2), (2, .25, 3)]) * vol
def place(total, parts):
    out = np.zeros(int(SR * total))
    for start, sig in parts:
        i = int(SR * start); out[i:i + len(sig)] += sig[:len(out) - i]
    return out
def save(name, x, peak=0.85):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

save('move', tock(190, 0.06, 0.5, 1, 0.18))
save('capture', place(0.3, [(0, tock(150, 0.09, 0.8, 1, 0.25)), (0.05, tock(95, 0.12, 0.3, 0.8, 0.25))]))
save('check', place(0.7, [(0, bell(880, .5, .3)), (0.12, bell(1320, .55, .3))]))
x = t(2.2)
gong = sum(a * np.sin(2 * np.pi * f * x) * np.exp(-x / d) for f, a, d in [(110, 1, 1.2), (165, .6, 0.9), (220, .5, 0.8), (330, .3, 0.5)])
save('checkmate', place(2.2, [(0, tock(120, .1, .6, 1, .3)), (0.05, gong * 0.9)]))
save('castle', place(0.4, [(0, tock(200, .06, .5, 1, .15)), (0.14, tock(170, .06, .5, 1, .15))]))
save('promote', place(0.9, [(i * 0.1, bell(f, .6, .25)) for i, f in enumerate([523.25, 659.25, 783.99, 1046.5])]))
x = t(0.03); save('click', np.sin(2 * np.pi * 1800 * x) * env(x, 0.0005, 0.006))
vic = place(2.4, [(i * 0.16, bell(f, 1.0, .5)) for i, f in enumerate([523.25, 659.25, 783.99, 1046.5])] + [(0.64, bell(1318.5, 1.6, .7))])
save('victory', vic)
dft = place(1.8, [(i * 0.28, bell(f, 1.0, .45)) for i, f in enumerate([440, 349.23, 293.66, 220])])
save('defeat', dft)
x = t(0.16); save('illegal', np.sign(np.sin(2 * np.pi * 110 * x)) * 0.5 * env(x, 0.002, 0.05))
# ambient pad loop
dur = 24.0; x = t(dur); chords = [[220, 261.63, 329.63], [174.61, 220, 261.63], [261.63, 329.63, 392], [196, 246.94, 293.66]]
m = np.zeros(len(x))
seg = dur / len(chords)
for i, ch in enumerate(chords):
    s0 = i * seg
    xi = x - s0
    w = np.clip(np.sin(np.pi * np.clip(xi / (seg + 2), 0, 1)) ** 2, 0, 1) * ((xi >= 0) & (xi <= seg + 2))
    m += sum(pad(f, x, 1) for f in ch) * w
m *= 0.5 + 0.5 * np.sin(2 * np.pi * x / 8) * 0.3
fade = np.minimum(1, np.minimum(x, dur - x) / 1.0)
m *= fade
save('music', m, 0.45)

# ------------------------------------------------------------- icons
def icon(size):
    S = size * 4
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    bg = Image.new('RGBA', (S, S))
    px = bg.load()
    for y in range(S):
        for x_ in range(S):
            d = math.hypot(x_ - S * .5, y - S * .35) / S
            k = min(1, d * 1.6)
            px[x_, y] = (int(40 - 24 * k), int(48 - 28 * k), int(80 - 55 * k), 255)
    mask = Image.new('L', (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S, S], radius=int(S * .22), fill=255)
    im.paste(bg, (0, 0), mask)
    d = ImageDraw.Draw(im)
    gold = (214, 175, 98, 255); light = (242, 217, 154, 255)
    cx = S / 2
    # king silhouette
    d.rounded_rectangle([cx - S * .26, S * .72, cx + S * .26, S * .78], radius=S * .02, fill=gold)
    d.polygon([(cx - S * .2, S * .72), (cx + S * .2, S * .72), (cx + S * .12, S * .45), (cx - S * .12, S * .45)], fill=light)
    d.ellipse([cx - S * .17, S * .33, cx + S * .17, S * .5], fill=light)
    d.rectangle([cx - S * .03, S * .13, cx + S * .03, S * .33], fill=gold)
    d.rectangle([cx - S * .1, S * .19, cx + S * .1, S * .25], fill=gold)
    d.arc([S * .04, S * .04, S * .96, S * .96], 0, 360, fill=(214, 175, 98, 90), width=int(S * .01))
    return im.resize((size, size), Image.LANCZOS)

for name, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    p = os.path.join(RES, 'mipmap-' + name); os.makedirs(p, exist_ok=True)
    icon(size).save(os.path.join(p, 'ic_launcher.png'))
os.makedirs('assets_preview', exist_ok=True) if False else None
print('assets generated')
