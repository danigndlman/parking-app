"""The advert's sound, cut from finished CC0 recordings: python3 mix.py guitar|funk out.wav. Sources: sound/SOURCES.md."""
import pathlib, subprocess, sys
import numpy as np

R = 48000; LENGTH = 30; HERE = pathlib.Path(__file__).parent / 'sound'
# The pictures are cut at 120 beats a minute, so a bar is two seconds. `start` is the first beat in the file.
# `radio` are the three bars before the space is found, `song` the bars from there to the song's own ending.
SONGS = {
    'guitar': dict(file='advertime.mp3', bpm=120, start=.185, radio=[13, 14, 15], song=[(16, 18), (56, 66)]),
    'funk': dict(file='funkeriffic.mp3', bpm=112, start=.012, radio=[5, 6, 7], song=[(85, 97)]),
}

def load(name, filters='anull'):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', HERE / name, '-af', filters, '-ac', '2', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()

def bandpass(x, low, high):
    f = np.fft.rfftfreq(len(x), 1 / R)[:, None]
    return np.fft.irfft(np.fft.rfft(x, axis=0) / np.sqrt((1 + (low / np.maximum(f, 1)) ** 6) * (1 + (f / high) ** 6)), len(x), axis=0)

out = np.zeros((R * LENGTH, 2))
def put(x, at, gain=1.0, pan=0.0):
    i = max(0, round(at * R)); n = min(len(x), len(out) - i)
    if n > 0: out[i:i + n] += x[:n] * gain * [1 - max(0, pan), 1 + min(0, pan)]

def main(which, path):
    song = SONGS[which]; speed = 120 / song['bpm']
    music = load(song['file'], 'anull' if speed == 1 else f'rubberband=tempo={speed}')
    fade = round(.012 * R)
    def bars(first, last):  # with a short fade on both sides, so joins make no click
        i = round((song['start'] / speed + first * 2) * R) - fade; x = music[max(0, i):i + round((last - first) * 2 * R) + 2 * fade].copy()
        x[:fade] *= np.linspace(0, 1, fade)[:, None]; x[-fade:] *= np.linspace(1, 0, fade)[:, None]
        return x
    # Until the space is found the music is only the small radio of the car.
    radio = bars(song['radio'][0], song['radio'][-1] + 1).mean(1, keepdims=True).repeat(2, 1)
    radio = np.tanh(bandpass(radio, 420, 2600) * 3) / 3
    radio[:R // 3] *= np.linspace(0, 1, R // 3)[:, None]
    put(radio, -fade / R, 1.9)
    at = 6.0
    for first, last in song['song']: put(bars(first, last), at - fade / R); at += (last - first) * 2
    level = np.sqrt(np.mean(out[6 * R:24 * R] ** 2)); out[:] *= .2 / level

    fx = {f.stem: load(f.name) for f in HERE.iterdir() if f.stem not in ('advertime', 'funkeriffic', 'SOURCES')}
    for k in fx: fx[k] = fx[k] / np.abs(fx[k]).max()
    def hit(name, at, gain, pan=0): put(fx[name], at - np.argmax(np.abs(fx[name]).max(1)) / R, gain, pan)
    for i in range(11): hit('click' if i % 2 == 0 else 'click-off', .25 + i * .36, .11, -.25)  # the indicator, while circling
    for at in (2, 4): hit('swoosh', at, .2)
    for i in range(9): hit('plop' if i % 2 else 'mouth-pop', 4.2 + i * .14, .13, .5 if i % 2 else -.5)  # the red pins land
    hit('thump', 6, .4); hit('triangle', 6.35, .2, .2)
    for i, at in enumerate((9.5, 13, 16, 19, 22, 25)): hit('swoosh' if i % 2 else 'woosh', at, .26); hit('swipe', at + .05, .05)
    hit('thump', 10.7, .25); hit('thump', 26.2, .22); hit('triangle', 26.25, .14, .2)
    for i in range(3): hit('plop', 13.85 + i * .5, .16, .4 if i % 2 else -.4)
    hit('plop', 16.6, .16, -.4)

    raw = subprocess.run(['ffmpeg', '-v', 'info', '-f', 'f64le', '-ar', str(R), '-ac', '2', '-i', '-', '-af', 'ebur128', '-f', 'null', '-'], input=out.tobytes(), capture_output=True).stderr.decode()
    gain = -14 - float(raw.rsplit('I:', 1)[1].split()[0])
    fades = f'volume={gain:.2f}dB,alimiter=limit=0.84:level=0:attack=2:release=60,afade=t=out:st={LENGTH - .8}:d=0.8'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f64le', '-ar', str(R), '-ac', '2', '-i', '-', '-af', fades, '-c:a', 'pcm_s16le', path], input=out.tobytes(), check=True)
main(*sys.argv[1:])
