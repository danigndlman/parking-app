"""The street of the advert, cut from real footage: python3 street.py <folder with the clips> <out>.
Writes 228 pictures (9.5 s at 24 a second). The clips and their licence: footage/SOURCES.md. Needs opencv."""
import os, sys
import cv2, numpy as np

CLIPS, OUT = sys.argv[1], sys.argv[2]; os.makedirs(OUT, exist_ok=True); W, H = 1080, 1920
# clip, first frame, how many, left edge of the upright cut (landscape clips), exposure
CUTS = [('34562', 4, 48, 0, 1.22), ('42039', 98, 48, 420, 1.05), ('40747', 26, 48, 0, 1.18), ('49817', 166, 84, 1190, 1.32)]

def frames(name, first, count):
    c = cv2.VideoCapture(f'{CLIPS}/{name}.mp4'); c.set(cv2.CAP_PROP_POS_FRAMES, first)
    return [c.read()[1] for _ in range(count)]

def graded(f, gain):  # one exposure and a slightly cooler shadow, so that four cameras sit together
    x = np.arange(256) / 255; y = 1 - (1 - np.minimum(x * gain, 1)) ** 1.0; y = y * .94 + .06 * (3 * y ** 2 - 2 * y ** 3)
    lut = np.stack([np.clip(y + .012 * (1 - y), 0, 1), y, np.clip(y - .004 * (1 - y), 0, 1)], 1)
    return cv2.LUT(f, (lut * 255).astype(np.uint8)[None])

# The free bays of the car park in frame 215 of its clip: two columns of twenty, 42.15 pixels apart, one side and the other.
REF = 215; TOP = 55.5; PITCH = 42.15
TAKEN = {(0, 17), (1, 17), (3, 0), (2, 19), (3, 19)}  # a white pickup with its shadow, and two blue cars
BAYS = [(k, r, x0 + 900, TOP + r * PITCH, x1 + 900, TOP + (r + 1) * PITCH) for k, (x0, x1) in enumerate(((357, 438), (440, 525), (640, 722), (724, 807))) for r in range(20) if (k, r) not in TAKEN]

def lit(big, scale, move, left, t):
    """Fills each free bay with green light, spreading from the middle of the picture."""
    light = np.zeros((H // 2, W // 2), np.float32); s = scale / 2
    for k, r, x0, y0, x1, y1 in BAYS:
        at = .5 + np.hypot((x0 + x1) / 2 - 1500, (y0 + y1) / 2 - 470) / 520; a = min(1, max(0, (t - at) / .28))
        if a <= 0: continue
        a = a * a * (3 - 2 * a); flash = 1 + .5 * max(0, 1 - (t - at) / .7)
        p = np.float32([[x0 + 4, y0 + 3.5], [x1 - 4, y0 + 3.5], [x1 - 4, y1 - 3.5], [x0 + 4, y1 - 3.5]]) @ move[:, :2].T + move[:, 2]
        p = ((p - [left, 0]) * s * 16).round().astype(np.int32); one = np.zeros_like(light)
        cv2.fillPoly(one, [p], .42 * a * flash, cv2.LINE_AA, 4); cv2.polylines(one, [p], True, .95 * a * flash, 2, cv2.LINE_AA, 4); light = np.maximum(light, one)
    small = cv2.resize(light, None, fx=.25, fy=.25, interpolation=cv2.INTER_AREA); haze = cv2.resize(cv2.GaussianBlur(small, (0, 0), 7), (W // 2, H // 2))
    fade = np.clip((1490 - np.arange(H)) / 170, 0, 1).astype(np.float32)[:, None, None]  # calm ground under the words
    light = cv2.resize(light + haze * .35, (W, H))[..., None] * fade; ground = big.astype(np.float32) / 255
    colour = np.float32([.40, .98, .16])  # blue, green, red
    return np.clip((ground * (1 - .25 * np.minimum(light, 1)) + colour * light * (.42 + 1.1 * ground)) * 255, 0, 255).astype(np.uint8)

def tracked(fs, first):
    grey = lambda f: cv2.cvtColor(f, cv2.COLOR_BGR2GRAY); orb = cv2.ORB_create(3000); match = cv2.BFMatcher(cv2.NORM_HAMMING, True); k0, d0 = orb.detectAndCompute(grey(fs[REF - first]), None); out = []
    for f in fs:
        k, d = orb.detectAndCompute(grey(f), None); q = match.match(d0, d)
        out.append(cv2.estimateAffinePartial2D(np.float32([k0[m.queryIdx].pt for m in q]), np.float32([k[m.trainIdx].pt for m in q]), ransacReprojThreshold=1.5)[0])
    m = np.stack(out); pad = np.pad(m, ((3, 3), (0, 0), (0, 0)), 'edge'); return [pad[i:i + 7].mean(0) for i in range(len(m))]

n = 0
for name, first, count, left, gain in CUTS:
    fs = frames(name, first, count); moves = tracked(fs, first) if name == '49817' else None
    for i, f in enumerate(fs):
        h, w = f.shape[:2]; cut = f if h > w else f[:, left:left + round(h * W / H)]
        big = graded(cv2.resize(cut, (W, H), interpolation=cv2.INTER_LANCZOS4), gain)
        if moves: big = lit(big, H / h, moves[i], left, i / 24)
        cv2.imwrite(f'{OUT}/{n:05d}.jpg', big, [cv2.IMWRITE_JPEG_QUALITY, 95]); n += 1
print(n, 'pictures')
