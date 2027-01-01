"""The Short's sound, from the same CC0 recordings as the advert: python3 mix.py out.wav. Sources: ../sound/SOURCES.md."""
import pathlib, subprocess, sys
import numpy as np

R, LENGTH = 48000, 18
SOUND = pathlib.Path(__file__).parent.parent / 'sound'
SPEED, START = 120 / 112, .012  # Funkeriffic, brought to a bar every two seconds
LAND = 4.26                     # the phone hits the road

def load(name, filters='anull'):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', SOUND / name, '-af', filters, '-ac', '2', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()
def bandpass(x, low, high):
    f = np.fft.rfftfreq(len(x), 1 / R)[:, None]
    return np.fft.irfft(np.fft.rfft(x, axis=0) / np.sqrt((1 + (low / np.maximum(f, 1)) ** 6) * (1 + (f / high) ** 6)), len(x), axis=0)

out = np.zeros((R * LENGTH, 2))
def put(x, at, gain=1., pan=0.):
    i = max(0, round(at * R)); n = min(len(x), len(out) - i)
    if n > 0: out[i:i + n] += x[:n] * gain * [1 - max(0, pan), 1 + min(0, pan)]

music, fade = load('funkeriffic.mp3', f'rubberband=tempo={SPEED}'), round(.012 * R)
def bars(first, last):
    i = round((START / SPEED + first * 2) * R) - fade; x = music[max(0, i):i + round((last - first) * 2 * R) + 2 * fade].copy()
    x[:fade] *= np.linspace(0, 1, fade)[:, None]; x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return x
song = bars(90, 97); level = np.sqrt(np.mean(song ** 2)); put(song * .2 / level, 4 - fade / R)
# While the car goes round, the music is only its small radio. It opens up when the phone comes.
radio = np.tanh(bandpass(bars(6, 8).mean(1, keepdims=True).repeat(2, 1), 350, 3000) * 3) / 3
put(radio * .15 / np.sqrt(np.mean(radio ** 2)), -fade / R)

fx = {f.stem: load(f.name) for f in SOUND.iterdir() if f.suffix in ('.ogg', '.wav')}
def hit(name, at, gain, pan=0., rate=1.):
    x = fx[name] / np.abs(fx[name]).max()
    if rate != 1: k = np.arange(0, len(x) - 1, rate); x = np.stack([np.interp(k, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    put(x, at - np.argmax(np.abs(x).max(1)) / R, gain, pan)
for i in range(5): hit('click' if i % 2 == 0 else 'click-off', .2 + i * .36, .12, -.25)  # the indicator
for i in range(4): hit('swoosh', 2 + i * .5, .2, (-.4, .4, -.2, .2)[i], 1 + i * .12)  # a lap on every beat
hit('woosh', LAND - .12, .22); hit('thump', LAND, .75, 0, .8)
for i in range(3): hit('click', 6.5 + i * .5, .16, .2)
hit('woosh', 10.95, .3); hit('triangle', 12.15, .2, .2); hit('swoosh', 14.5, .16); hit('thump', 14.72, .3); hit('woosh', 17.05, .16)
traffic = fx['traffic'][round(15.8 * R):round(19.9 * R)].copy(); k = np.arange(len(traffic)) / R
put(traffic * np.interp(k, (0, .05, 3.8, 4.1), (0, 1, 1, 0))[:, None], 0, .45)

def run(filters, *to): return subprocess.run(['ffmpeg', '-v', 'info', '-y', '-f', 'f64le', '-ar', str(R), '-ac', '2', '-i', '-', '-af', filters, *to], input=out.tobytes(), capture_output=True, check=True).stderr.decode()
gain = -14 - float(run('ebur128', '-f', 'null', '-').rsplit('I:', 1)[1].split()[0])
run(f'volume={gain:.2f}dB,alimiter=limit=0.84:level=0:attack=2:release=60,afade=t=out:st={LENGTH - .15}:d=0.15', '-c:a', 'pcm_s16le', sys.argv[1])
