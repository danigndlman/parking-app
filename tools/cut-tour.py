"""Cuts the slow recording of a visit to the app into pieces, each at its own speed, joined by short dissolves.
python3 tools/cut-tour.py <recording.mp4> <out.mp4> '[[from, to, speed], ...]'   (seconds in the recording)
It prints the second at which each piece begins, for the chapters of the demo page."""
import json
import subprocess
import sys

DISSOLVE = .2


def main(source, target, pieces):
    inputs, filters, starts, length, last = [], [], [0], 0, 'v0'
    for i, (start, end, speed) in enumerate(pieces):
        lasts = (end - start) / speed
        inputs += ['-ss', str(start), '-t', str(end - start), '-i', source]
        filters.append(f'[{i}:v]setpts=(PTS-STARTPTS)/{speed},fps=60,scale=618:1338,crop=616:1338,'
                       f'tpad=stop_mode=clone:stop_duration=1,trim=duration={lasts:.3f},'
                       f'setpts=PTS-STARTPTS,format=yuv420p,settb=1/60[v{i}]')
        if i == 0:
            length = lasts
            continue
        at = length - DISSOLVE
        filters.append(f'[{last}][v{i}]xfade=duration={DISSOLVE}:offset={at:.3f}[x{i}]')
        starts.append(round(at, 1))
        length, last = at + lasts, f'x{i}'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *inputs, '-filter_complex', ';'.join(filters), '-map', f'[{last}]',
                    '-c:v', 'libx264', '-preset', 'fast', '-crf', '20', '-movflags', '+faststart', '-an', target], check=True)
    print(starts, round(length, 1))


main(sys.argv[1], sys.argv[2], json.loads(sys.argv[3]))
