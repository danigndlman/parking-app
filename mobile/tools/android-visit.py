"""Installs the app on a running emulator, walks through it like a driver, and keeps a picture of every screen.

    python3 tools/android-visit.py <folder with park-and-ride.apk>
"""
import json
import pathlib
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as tree

out = pathlib.Path(sys.argv[1])
words = json.load(open(pathlib.Path(__file__).parent.parent / "src/words.json"))["he"]
app = "com.danigendelman.parkandride"
problems = []


def adb(*parts, binary=False):
    done = subprocess.run(["adb", *parts], capture_output=True, timeout=120)
    return done.stdout if binary else done.stdout.decode(errors="replace")


def shot(name):
    (out / f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p", binary=True))


def nodes():
    # The map never rests, so reading the screen sometimes has to be tried again.
    for _ in range(4):
        adb("shell", "uiautomator", "dump", "/sdcard/screen.xml")
        text = adb("shell", "cat", "/sdcard/screen.xml")
        try:
            return [node.attrib for node in tree.fromstring(text[text.index("<"):]).iter("node")]
        except (ValueError, tree.ParseError):
            time.sleep(1)
    return []


def place(node):
    left, top, right, bottom = map(int, re.findall(r"-?\d+", node["bounds"]))
    return (left + right) // 2, (top + bottom) // 2


def find(text, seconds=20):
    end = time.time() + seconds
    while time.time() < end:
        for node in reversed(nodes()):
            if text in (node.get("text", ""), node.get("content-desc", "")) or node.get("content-desc", "").startswith(text + ","):
                return place(node)
        time.sleep(1)
    raise LookupError(text)


def tap(key, seconds=20):
    x, y = find(words[key], seconds)
    adb("shell", "input", "tap", str(x), str(y))


def step(name, act):
    try:
        act()
    except Exception as problem:  # the visit goes on, and the picture shows what was there instead
        problems.append(f"{name}: {problem!r}")
        shot(f"{name}-FAILED")


def here(latitude, longitude):
    adb("emu", "geo", "fix", str(longitude), str(latitude))


print(adb("install", "-r", str(out / "park-and-ride.apk")))
adb("shell", "settings", "put", "system", "system_locales", "he-IL")
adb("shell", "cmd", "locale", "set-app-locales", app, "--locales", "he-IL")
adb("shell", "pm", "grant", app, "android.permission.ACCESS_FINE_LOCATION")
adb("shell", "pm", "grant", app, "android.permission.ACCESS_COARSE_LOCATION")
adb("shell", "settings", "put", "secure", "location_mode", "3")
adb("logcat", "-c")
here(32.0704, 34.7737)
adb("shell", "monkey", "-p", app, "-c", "android.intent.category.LAUNCHER", "1")


def welcome():
    find(words["onboarding.continue"], 60)
    shot("01-welcome")
    tap("onboarding.continue")


def lobby():
    try:  # Google's own question about exact location
        x, y = find("Turn on", 12)
        shot("01-google-asks")
        adb("shell", "input", "tap", str(x), str(y))
    except LookupError:
        pass
    for _ in range(4):
        here(32.0704, 34.7737)
        time.sleep(2)
    find(words["lobby.go"], 60)
    time.sleep(12)
    shot("02-lobby")


def report():
    tap("report.button")
    time.sleep(2)
    shot("03-report")
    tap("level.open")
    time.sleep(2)
    shot("04-reported")


def search():
    tap("home.search")
    time.sleep(3)
    # `input text` knows only Latin letters. The English names are in the list too.
    # The first letter can get lost while the keyboard opens, so one is typed and deleted before.
    adb("shell", "input", "text", "a")
    time.sleep(2)
    adb("shell", "input", "keyevent", "67", "67")
    adb("shell", "input", "text", "dizengoff")
    time.sleep(4)
    shot("05-search")
    adb("shell", "input", "keyevent", "66")
    time.sleep(14)
    shot("06-destination")


def settings():
    tap("home.settings")
    time.sleep(2)
    shot("07-settings")
    # The back button closes a sheet and not the app.
    adb("shell", "input", "keyevent", "4")
    time.sleep(2)
    find(words["lobby.go"])


def drive():
    tap("lobby.go")
    time.sleep(8)
    shot("08-drive")
    for i in range(6):
        here(32.0704 + i * 0.00005, 34.7737)
        time.sleep(1)
    shot("09-drive-on")
    tap("nav.end")
    time.sleep(3)


def car():
    tap("home.settings")
    tap("home.parkedCar")
    time.sleep(2)
    tap("home.saveHere")
    time.sleep(2)
    shot("10-car")
    adb("shell", "input", "keyevent", "4")


def the_map():
    """Asks the page of the map itself whether it draws. Works only in a build made with EXPO_PUBLIC_DEMO=1."""
    import urllib.request
    import websocket  # pip install websocket-client

    pid = adb("shell", "pidof", app).strip()
    adb("forward", "tcp:9222", f"localabstract:webview_devtools_remote_{pid}")
    pages = json.load(urllib.request.urlopen("http://localhost:9222/json", timeout=10))
    link = websocket.create_connection(pages[0]["webSocketDebuggerUrl"], timeout=30, suppress_origin=True)
    link.send(json.dumps({"id": 1, "method": "Runtime.evaluate", "params": {"awaitPromise": True, "returnByValue": True, "expression": """
      new Promise(done => {
        const errors = [], canvas = cityMap.getCanvas(), gl = canvas.getContext('webgl2') ?? canvas.getContext('webgl');
        cityMap.on('error', event => errors.push(String(event.error?.message ?? event.error)));
        cityMap.once('render', () => {
          const points = [];
          for (let i = 1; i < 6; i++) {
            const dot = new Uint8Array(4);
            gl.readPixels(canvas.width / 2, canvas.height * i / 6, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, dot);
            points.push([...dot].join());
          }
          setTimeout(() => done({ agent: navigator.userAgent, size: [canvas.width, canvas.height, canvas.clientWidth, canvas.clientHeight], ratio: devicePixelRatio,
            style: cityMap.isStyleLoaded(), loaded: cityMap.loaded(), layers: cityMap.getStyle()?.layers?.length, tiles: cityMap.areTilesLoaded(),
            lost: gl.isContextLost(), problem: gl.getError(), version: gl.getParameter(gl.VERSION), maker: gl.getParameter(gl.RENDERER), points, errors }), 5000);
        });
        cityMap.triggerRepaint();
        setTimeout(() => done({ agent: navigator.userAgent, never: 'drawn', style: cityMap.isStyleLoaded(), errors }), 15000);
      })"""}}))
    while True:
        answer = json.loads(link.recv())
        if answer.get("id") == 1:
            break
    (out / "map.json").write_text(json.dumps(answer["result"], indent=1))
    print(json.dumps(answer["result"]))


for part in (welcome, lobby, the_map, report, search, settings, drive, car):
    step(part.__name__, part)

log = adb("logcat", "-d", "-v", "brief")
lines = [line for line in log.splitlines() if re.search(r"ReactNativeJS|AndroidRuntime|chromium|parkandride.*(crash|ANR|died)", line)]
(out / "log.txt").write_text("\n".join(lines[-400:]))
if "FATAL EXCEPTION" in log:
    problems.append("the app crashed: see log.txt")
(out / "result.txt").write_text("\n".join(problems) or "No problems")
print("\n".join(problems) or "No problems")
sys.exit(bool(problems))
