"""The advert's own music, made from scratch: python3 music.py out.wav. 120 beats a minute, cut to the pictures."""
import sys, wave
import numpy as np
R = 44100; L = 30.0; N = int(R * L)
left, right = np.zeros(N), np.zeros(N)
rng = np.random.default_rng(4)

def put(sound, at, gain=1.0, pan=0.0):
    i = int(at * R); n = min(len(sound), N - i)
    if n > 0: left[i:i + n] += sound[:n] * gain * (1 - max(0, pan)); right[i:i + n] += sound[:n] * gain * (1 + min(0, pan))
def T(s): return np.arange(int(s * R)) / R
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def low(x, a):  # one-pole filter through the spectrum
    f = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / a) ** 4), len(x))
def high(x, a): return x - low(x, a)
def kick():
    t = T(.38); return np.sin(2 * np.pi * (48 * t + 26 * (1 - np.exp(-t * 28)) / 5)) * np.exp(-t * 9) + .25 * rng.normal(size=len(t)) * np.exp(-t * 400)
def clap():
    t = T(.28); e = sum(np.where(t > d, np.exp(-(t - d) * 60), 0) for d in (0, .011, .022)) + np.exp(-t * 18) * .5
    return high(low(rng.normal(size=len(t)), 6500), 900) * e * .5
def hat(open_=False):
    t = T(.2 if open_ else .05); return high(rng.normal(size=len(t)), 7500) * np.exp(-t * (18 if open_ else 80))
def bass(m, s):
    t = T(s); f = hz(m); x = np.sin(2 * np.pi * f * t) + .45 * np.sign(np.sin(2 * np.pi * f * t)) * .6
    return low(x, 420) * np.minimum(1, t * 200) * np.exp(-t * 3.2)
def pluck(m, s=.5, bright=3200):
    t = T(s); f = hz(m); x = sum(np.sin(2 * np.pi * f * k * t + k) / k * np.exp(-t * (4 + 3 * k)) for k in range(1, 7))
    return low(x, bright) * np.minimum(1, t * 600)
def pad(notes, s):
    t = T(s); x = sum(np.sin(2 * np.pi * hz(m) * (1 + d) * t) + .4 * np.sin(4 * np.pi * hz(m) * (1 - d) * t) for m in notes for d in (-.0025, .0025))
    return low(x, 1800) * np.minimum(1, t / .08) * np.minimum(1, (s - t) / .25)
def bell(m, s=1.6):
    t = T(s); f = hz(m); return (np.sin(2 * np.pi * f * t) + .5 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 6)) * np.exp(-t * 3.5)
def whoosh(s=.55):
    t = T(s); e = np.sin(np.pi * t / s) ** 2; x = rng.normal(size=len(t)); return (low(x, 900) * (1 - t / s) + high(low(x, 5200), 700) * t / s) * e
def boom():
    t = T(1.6); return np.sin(2 * np.pi * (38 * t + 3 * (1 - np.exp(-t * 9)))) * np.exp(-t * 2.4)

# 0 to 6: going round. An indicator ticks over a bass that does not resolve.
for i in range(12):
    t = i * .5
    put(high(rng.normal(size=int(.012 * R)), 2500) * .8, t, .22, -.3); put(high(rng.normal(size=int(.009 * R)), 1600) * .7, t + .25, .16, .3)
    put(bass(33 if i < 8 else 32, .45), t, .34); put(bass(33 if i < 8 else 32, .2), t + .375, .2)
for at in (0, 2, 4): put(boom(), at, .5); put(whoosh(), max(0, at - .3), .16)
put(pad([57, 60, 64], 4), 0, .02); put(pad([56, 59, 64], 2), 4, .026)
for i in range(9): put(pluck(52 + (i % 3), .25, 1400), 4 + .1 + i * .14, .12)
t = T(1.0); put(high(rng.normal(size=len(t)), 1500) * t ** 2.5, 5.0, .22)

# From 6: the space is found. F, C, G and A minor, two beats of four each.
chords = [([53, 57, 60], 41), ([52, 55, 60], 36), ([50, 55, 59], 43), ([52, 57, 60], 45)]
arp = [0, 1, 2, 1, 2, 0, 2, 1]
put(boom(), 6, .7); put(bell(84), 6.12, .22); put(bell(91), 6.27, .2)
bars = np.arange(6, 25, 2)
for b, at in enumerate(bars):
    notes, root = chords[b % 4]; full = at >= 8
    put(pad([n + 12 for n in notes], 2.05), at, .022)
    for s in range(16):
        w = at + s * .125
        if w >= 25: break
        if s % 2 == 0: put(pluck(notes[arp[s // 2]] + 12 + (12 if s in (6, 14) else 0), .5), w, .15, .35 if s % 4 else -.35)
        if s in (0, 3, 6, 8, 11, 14): put(bass(root, .3), w, .42)
        if full: put(hat(s % 4 == 2), w, .07 if s % 4 else .045, .2)
    for q in range(4):
        if at + q * .5 < 25: put(kick(), at + q * .5, .62)
        if full and q % 2 and at + q * .5 < 25: put(clap(), at + q * .5, .3)
melody = [(13, 77), (13.5, 79), (14, 81), (15, 76), (15.5, 79), (16, 84), (17, 79), (17.5, 83), (18, 86), (19, 81), (19.5, 84), (20, 88), (21, 77), (21.5, 81), (22, 84), (23, 79), (23.5, 83), (24, 86), (24.5, 88)]
for at, m in melody: put(pluck(m, .7, 5200), at, .16, .1); put(pluck(m, .5, 3000), at + .375, .05, -.6)
for at in (9.5, 13, 16, 19, 22, 25): put(whoosh(), at - .3, .3)
put(boom(), 9.5, .7); put(bell(88), 10.45, .2)
for k in range(3): put(bell(76 + 4 * k, .7), 13.7 + k * .5, .13)

# From 25: the logo, one long chord.
put(boom(), 25, .9); put(pad([53, 57, 60, 65, 69], 4.6), 25, .05)
for k, m in enumerate((77, 81, 84, 89)): put(bell(m, 3), 25.85 + k * .12, .15, (-1) ** k * .4)
put(pad([48, 55, 60, 64, 67], 1.2), 28.75, .0)

x = np.stack([left, right]); f = T(L); x *= np.minimum(1, (L - f) / .9)
d = int(.19 * R); wet = np.zeros_like(x)  # a little room
for k in range(1, 5): wet[:, d * k:] += x[::(-1) ** k, :-d * k] * .16 / k
x = np.tanh((x + wet) * 1.25); x *= .89 / np.abs(x).max()
with wave.open(sys.argv[1], 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes((x.T * 32767).astype('<i2').tobytes())
