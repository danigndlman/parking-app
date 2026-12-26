"""The advert's toy city, path traced: python toy.py <kit gltf folder> <screens> <out> <width> <samples> <frames, such as 0-599:2>.
Frame n is second n / 24 of the advert. Drawn on every other frame, like stop motion. The models are Kay Lousberg's City
Builder Bits (CC0). The phone's screen is left dark for the camera, though it lights the set; `corners.json` says where it
is from second 9.5 on, and advert.js lays the real recording there."""
import bpy, json, math, os, random, sys, time
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

KIT, SCREENS, OUT, WIDTH, SAMPLES, FRAMES = *sys.argv[1:4], int(sys.argv[4]), int(sys.argv[5]), sys.argv[6]
FPS = 24
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene; D = bpy.data; R = random.Random(4)
mix = lambda a, b, t: a + (b - a) * t
clamp = lambda t: min(1., max(0., t))
ease = lambda t: clamp(t) ** 2 * (3 - 2 * clamp(t))

# ---- the kit
def material(name, color, rough=.4, metal=0., coat=0.):
    m = D.materials.new(name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']
    for k, v in (('Base Color', (*color, 1)), ('Roughness', rough), ('Metallic', metal), ('Coat Weight', coat), ('Coat Roughness', .02)): p.inputs[k].default_value = v
    return m, p
paint, p = material('painted', (1, 1, 1), .42, 0, .25); p.inputs['Coat Roughness'].default_value = .25
tex = paint.node_tree.nodes.new('ShaderNodeTexImage'); tex.image = D.images.load(f'{KIT}/citybits_texture.png'); paint.node_tree.links.new(tex.outputs[0], p.inputs['Base Color'])
round_ = paint.node_tree.nodes.new('ShaderNodeBevel'); round_.samples = 4; round_.inputs['Radius'].default_value = .012; paint.node_tree.links.new(round_.outputs[0], p.inputs['Normal'])

BODY = {'car_hatchback': (4, 1), 'car_sedan': None, 'car_stationwagon': None}  # the palette square of the body; the rest are found below
PALETTE = {'yellow': (3, 1), 'red': (4, 1), 'sky': (1, 1), 'teal': (1, 2), 'green': (2, 2), 'orange': (7, 0), 'white': (1, 0), 'cream': (5, 1), 'pink': (7, 2), 'steel': (2, 1), 'pale blue': (0, 1)}
kit = {}
def load(name):
    if name not in kit:
        old = set(D.objects); bpy.ops.import_scene.gltf(filepath=f'{KIT}/{name}.gltf'); kit[name] = []
        for o in [o for o in D.objects if o not in old]:
            if o.type == 'MESH': o.data.materials.clear(); o.data.materials.append(paint); kit[name].append((o.data, o.matrix_world.copy()))
            D.objects.remove(o)
    return kit[name]
square = lambda uv: (int(uv.x * 8), 3 - int(uv.y * 4))
def add(name, x=0., y=0., turn=0., scale=1., z=0., color=None):
    e = D.objects.new(name, None); S.collection.objects.link(e); parts = load(name)
    if color:
        key = f'{name} {color}'
        if key not in kit:
            count = {}
            for l in parts[0][0].uv_layers[0].data: count[square(l.uv)] = count.get(square(l.uv), 0) + 1
            for k in ((4, 0), (3, 0), (0, 0), (2, 0), (1, 0), (0, 3), (1, 3)): count.pop(k, 0)
            old = BODY.get(name) or max(count, key=count.get); new = PALETTE[color]; me = parts[0][0].copy()
            for l in me.uv_layers[0].data:
                if square(l.uv) == old: l.uv.x += (new[0] - old[0]) / 8; l.uv.y -= (new[1] - old[1]) / 4
            kit[key] = [(me, parts[0][1])] + parts[1:]
        parts = kit[key]
    for me, m in parts: o = D.objects.new(name, me); S.collection.objects.link(o); o.parent = e; o.matrix_local = m
    e.location = (x, y, z); e.rotation_euler.z = math.radians(turn); e.scale = scale if isinstance(scale, tuple) else (scale,) * 3; return e

# ---- the city: blocks of two by three houses, streets with parked cars on both sides
WIDE, PX, PY, CAR, FLOOR = 1.4, 6.8, 8.8, .92, .073 + .066
LANE, PARKED, BAY = .42, 1.045, 1.0
HOUSES = 'ABCDEFGH'; COLORS = ['red', 'sky', 'teal', 'green', 'orange', 'white', 'cream', 'pink', 'steel', 'pale blue', 'white', 'sky']
KINDS = ['car_hatchback', 'car_sedan', 'car_stationwagon']
GOAL = (0, 3)  # the space that is free: column 0, bay number 4 on the right
goal_y = 1.9 + GOAL[1] * BAY
def car(x, y, turn, color=None, kind=None): return add(kind or R.choice(KINDS), x, y, turn, CAR, FLOOR, color or R.choice(COLORS))
for i in range(-2, 3):
    for j in range(-2, 5):
        x, y = i * PX, j * PY
        add('road_junction', x, y, 0, (WIDE, WIDE, 1))
        for k in range(3): add('road_straight_crossing' if k == 2 and (i + j) % 2 == 0 and (i or j) else 'road_straight', x, y + WIDE + 1 + 2 * k, 0, (WIDE, 1, 1))
        for k in range(2): add('road_straight', x + WIDE + 1 + 2 * k, y, 90, (WIDE, 1, 1))
        last = None
        for a in range(2):
            for b in range(3):
                h = R.choice([h for h in HOUSES if h != last]); last = h
                add(f'building_{h}', x + WIDE + 1 + 2 * a, y + WIDE + 1 + 2 * b, 90 if a else -90)
        near = abs(i) < 2 and -1 <= j <= 3
        if near:
            for b in range(6):
                for side in (-1, 1):
                    yy = y + 1.9 + b * BAY
                    if j == 0 and i == 0 and side == 1: yy += .32 if b > GOAL[1] else -.18
                    if j == 0 and i == 0 and side == 1 and b == GOAL[1]: continue
                    if (i + j) % 2 == 0 and b == 4 and not (i == 0 and j == 0): continue  # the crossing
                    car(x + side * PARKED + R.uniform(-.02, .02), yy + R.uniform(-.05, .05), (180 if side == 1 else 0) + R.uniform(-1.5, 1.5))
            for b in range(3):
                add('streetlight', x + 1.36, y + 2.4 + 2 * b, 0, 1.1, .1); add('streetlight', x - 1.36, y + 3.4 + 2 * b, 180, 1.1, .1)
            for b in range(4):
                if R.random() < .7: add(R.choice(['bush', 'firehydrant', 'bush']), x + 1.42 * R.choice((-1, 1)), y + 1.95 + 1.5 * b, 0, 1, .1)

# ---- a square for the phone, a roundabout far from the city
Q = Vector((0, -80, 0))
def disc(name, r, z, color, at=Q, rough=.5, high=.12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=r, depth=high, location=(at.x, at.y, z - high / 2)); o = bpy.context.object; o.name = name
    m = o.modifiers.new('b', 'BEVEL'); m.width = min(.05, high * .4); m.segments = 4
    for q in o.data.polygons: q.use_smooth = len(q.vertices) == 4
    o.data.materials.append(material(name, color, rough)[0] if isinstance(color, tuple) else color); return o
disc('pavement', 60, .03, (.46, .50, .54)); disc('tarmac', 4.35, .08, (.075, .095, .12)); disc('kerb', 2.2, .15, (.72, .74, .74)); disc('grass', 2.05, .2, (.09, .36, .13))
for k in range(28):
    a = math.tau * k / 28; bpy.ops.mesh.primitive_cube_add(size=1, location=Q + Vector((math.cos(a) * 3.28, math.sin(a) * 3.28, .084)), rotation=(0, 0, a)); o = bpy.context.object; o.scale = (.05, .36, .006); o.data.materials.append(D.materials.get('white line') or material('white line', (.85, .85, .85), .6)[0])
for r, n, start in ((6.2, 13, 0), (8.6, 17, .13), (11, 22, .05), (13.5, 26, .1)):
    for k in range(n):
        a = math.tau * (k + start) / n
        if -math.pi * .80 < math.atan2(math.sin(a), math.cos(a)) < -math.pi * .20 : continue  # open towards the camera
        add(f'building_{R.choice("CDGH" if r > 6.5 else "ABEFCD")}', Q.x + math.cos(a) * r, Q.y + math.sin(a) * r, math.degrees(a) - 90 + 0, 1.12, .0)
for k in range(9): a = math.tau * k / 9 + .2; add('bush', Q.x + math.cos(a) * 1.8, Q.y + math.sin(a) * 1.8, 0, R.uniform(.7, 1.1), .19)
ring = [(car(0, 0, 0, c, k), a) for c, k, a in (('red', 'car_hatchback', .95), ('sky', 'car_sedan', 2.5), ('white', 'car_stationwagon', 5.5))]

# ---- the hero, the pin and the free space
hero = car(LANE, 0, 180, 'yellow', 'car_hatchback'); others = [car(-LANE, 0, 0, 'sky', 'car_sedan'), car(-LANE, 0, 0, 'red', 'car_stationwagon')]
green, _ = material('green', (.02, .56, .20), .25, 0, .6); white, _ = material('white', (.9, .9, .9), .4)
pin = D.objects.new('pin', None); S.collection.objects.link(pin)
ring_pts = [(0, 0), (.05, .06), (.13, .2), (.215, .34), (.275, .46), (.3, .58), (.285, .69), (.23, .79), (.14, .86), (.05, .885), (0, .89)]
v = []; f = []; N = 48
for r, z in ring_pts: v += [(r * math.cos(math.tau * i / N), r * math.sin(math.tau * i / N) * .55, z) for i in range(N)]
for k in range(len(ring_pts) - 1):
    for i in range(N): f.append((k * N + i, k * N + (i + 1) % N, (k + 1) * N + (i + 1) % N, (k + 1) * N + i))
me = D.meshes.new('pin'); me.from_pydata(v, [], f); me.materials.append(green)
for q in me.polygons: q.use_smooth = True
body = D.objects.new('pin body', me); body.parent = pin; S.collection.objects.link(body); m = body.modifiers.new('s', 'SUBSURF'); m.levels = m.render_levels = 2
bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=.165, depth=.36, location=(0, 0, .58), rotation=(math.pi / 2, 0, 0)); o = bpy.context.object; o.data.materials.append(white); o.parent = pin; m = o.modifiers.new('b', 'BEVEL'); m.width = .02; m.segments = 3
bpy.ops.mesh.primitive_plane_add(size=1, location=(PARKED, goal_y, .078)); pad = bpy.context.object; pad.scale = (.40, 1.34, 1); pad.location.y += .07; glow, p = material('free space', (.03, .62, .22), .5); pad.data.materials.append(glow); p.inputs['Emission Color'].default_value = (.03, .8, .25, 1); shine = p.inputs['Emission Strength']

# ---- the phone, 5 units high, standing on the roundabout
W, H, RAD, EDGE, K = 7.16, 14.96, 1.17, .27, .36
def outline(w, h, r, n=24):  # corners a little fuller than a circle, like the real ones
    pts = []
    for cx, cy, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(n + 1):
            t = math.radians(a + 90 * i / n); c, s = math.cos(t), math.sin(t); k = 2 / 2.35
            pts.append((cx + r * math.copysign(abs(c) ** k, c), cy + r * math.copysign(abs(s) ** k, s)))
    return pts
def slab(name, w, h, r, front, back, bevel, mat, parent):  # the outline pushed from `front` to `back`, with round edges
    rings = []; steps = 8
    for i in range(steps + 1): a = math.pi / 2 * i / steps; rings.append((bevel * (1 - math.sin(a)), front + bevel * (1 - math.cos(a))))
    for i in range(steps + 1): a = math.pi / 2 * i / steps; rings.append((bevel * (1 - math.cos(a)), back - bevel * (1 - math.sin(a))))
    v = []; f = []; n = None
    for inset, y in rings:
        edge = outline(w - 2 * inset, h - 2 * inset, r - inset * .8); n = len(edge); v += [(x, y, z) for x, z in edge]
    for k in range(len(rings) - 1):
        for i in range(n): j = (i + 1) % n; f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    f.append(tuple(range(n))); f.append(tuple((len(rings) - 1) * n + i for i in reversed(range(n))))
    me = D.meshes.new(name); me.from_pydata(v, [], f); me.materials.append(mat); me.update()
    for q in me.polygons: q.use_smooth = len(q.vertices) == 4
    o = D.objects.new(name, me); o.parent = parent; S.collection.objects.link(o); return o
phone = D.objects.new('phone', None); S.collection.objects.link(phone); phone.scale = (K,) * 3; phone.location = Q + Vector((0, 0, .2 + H / 2 * K))
frame, _ = material('titanium', (.30, .33, .38), .28, 1.); black, _ = material('black glass', (.002, .002, .003), .10, 0, .5)
slab('body', W, H, RAD, -.40, .40, .16, frame, phone); slab('glass', W - .14, H - .14, RAD - .07, -.425, 0, .05, black, phone)
for x, z, h in ((W / 2, 2.6, 1.9), (-W / 2, 3.3, 1.15), (-W / 2, 1.9, 1.15), (-W / 2, 4.75, .6)): slab('button', .14, h, .06, -.13, .13, .04, frame, phone).location = (x, 0, z)
SW, SH = W - 2 * EDGE, H - 2 * EDGE
glass, p = material('screen', (.001, .001, .002), .25, 0, 0); nt = glass.node_tree; p.inputs['Specular IOR Level'].default_value = .15
shot = nt.nodes.new('ShaderNodeTexImage'); path = nt.nodes.new('ShaderNodeLightPath'); inv = nt.nodes.new('ShaderNodeMath'); inv.operation = 'MULTIPLY_ADD'; inv.inputs[1].default_value = -.8; inv.inputs[2].default_value = .8
nt.links.new(path.outputs['Is Camera Ray'], inv.inputs[0]); nt.links.new(inv.outputs[0], p.inputs['Emission Strength']); nt.links.new(shot.outputs[0], p.inputs['Emission Color'])
pts = outline(SW, SH, RAD - EDGE); me = D.meshes.new('screen'); me.from_pydata([(x, -.427, z) for x, z in pts], [], [tuple(range(len(pts)))]); me.materials.append(glass)
uv = me.uv_layers.new()
for li in me.loops: c = me.vertices[li.vertex_index].co; uv.data[li.index].uv = (c.x / SW + .5, c.z / SH + .5)
screen = D.objects.new('screen', me); screen.parent = phone; S.collection.objects.link(screen)

# ---- late sun, a clear sky
sun = D.lights.new('sun', 'SUN'); sun.energy = 6.4; sun.angle = .035; sun.color = (1, .82, .60); SUN = D.objects.new('sun', sun); S.collection.objects.link(SUN)
w = D.worlds.new('w'); S.world = w; w.use_nodes = True; n = w.node_tree; bg = n.nodes['Background']; co = n.nodes.new('ShaderNodeTexCoord'); sep = n.nodes.new('ShaderNodeSeparateXYZ'); ramp = n.nodes.new('ShaderNodeValToRGB')
n.links.new(co.outputs['Generated'], sep.inputs[0]); n.links.new(sep.outputs['Z'], ramp.inputs[0]); n.links.new(ramp.outputs[0], bg.inputs[0]); e = ramp.color_ramp.elements
e[0].position = 0; e[0].color = (1, .72, .46, 1); e[1].position = .55; e[1].color = (.20, .50, .86, 1); q = e.new(.16); q.color = (.62, .78, .90, 1); bg.inputs[1].default_value = 1.05

cam = D.cameras.new('cam'); cam.sensor_fit = 'VERTICAL'; cam.sensor_height = 36; C = D.objects.new('cam', cam); S.collection.objects.link(C); S.camera = C; cam.dof.use_dof = True
def look(at, to, lens, sharp, stop):
    at, to = Vector(at), Vector(to); C.location = at; C.rotation_euler = (to - at).to_track_quat('-Z', 'Y').to_euler(); cam.lens = lens
    cam.dof.focus_distance = max(.2, (Vector(sharp) - at).dot((to - at).normalized())); cam.dof.aperture_fstop = stop
def place(o, x, y, turn): o.location.x, o.location.y = x, y; o.rotation_euler.z = math.radians(turn)

SHOTS = [('lobby/b0100.jpg', 3.5), ('cities/0120.jpg', 4), ('drive/0100.jpg', 4), ('report/b0100.jpg', 4)]
def shot_of(t):
    for i, (clip, long) in enumerate(SHOTS):
        if t < long - 1e-6 or i == 3: return i, clip, t / long
        t -= long
def pose(n):
    t = n / FPS; pin.hide_render = pad.hide_render = not 6 <= t < 9.5; SUN.rotation_euler = (math.radians(47), 0, math.radians(205 if t < 2 else -28))
    for o in body.parent.children: o.hide_render = pin.hide_render
    for k, o in enumerate(others): place(o, -LANE, -60 - 3 * k, 0)
    if t < 2:  # down the street, full on both sides
        y = -3.9 + 1.55 * t; place(hero, LANE, y, 180); place(others[0], -LANE, y - 1.2 - 1.2 * t, 0)
        look((-.12, y + 3.3 - .1 * t, .62), (.24, y, .50), 58, (LANE, y + .3, .3), .5)
    elif t < 4:  # from above, round the corner
        u = t - 2; r = .98; d = -2.6 + 2.0 * u; a = clamp(d / (r * math.pi / 2)); straight = min(0, d)
        cx, cy = LANE - r, PY - .42 + 0 - 0; cx = LANE - r; cy = PY + .42 - r
        if d < 0: place(hero, LANE, cy + d, 180)
        elif a < 1: place(hero, cx + r * math.cos(a * math.pi / 2), cy + r * math.sin(a * math.pi / 2), 180 + 90 * a)
        else: place(hero, cx - (d - r * math.pi / 2), PY + .42, 270)
        place(others[0], -LANE, PY + 5 - 1.1 * u, 0)
        look((3.2 - .2 * u, PY - 6.6 + .2 * u, 12.5), (-.1, PY - .3, 0), 62, (0, PY - .4, .1), .22)
    elif t < 6:  # past a row with no gap
        u = t - 4; y = PY + 1.7 + 1.75 * u; place(hero, LANE, y, 180)
        look((-.95, y - 1.95, .85), (.42, y + .3, .24), 38, (LANE, y - .1, .3), .45)
    elif t < 9.5:  # one space is free: past it, then back into it
        u = t - 6; past = goal_y + 1.16
        if u < 1.25: k = 1 - (1 - u / 1.25) ** 2; place(hero, LANE, mix(goal_y - 2.6, past, k), 180)
        else:
            k = ease((u - 1.4) / 1.45); y = mix(past, goal_y, k); x = mix(LANE, PARKED, ease(k)); place(hero, x, y, 180 + 38 * math.sin(math.pi * k) * (1 if k < 1 else 0))
        a = ease(u / 3.4); look((mix(-1.05, -1.0, a), goal_y + mix(-4.3, -2.75, a), mix(2.7, 1.75, a)), (mix(.62, .86, a), goal_y + mix(.05, .1, a), mix(.30, .30, a)), mix(46, 44, a), (PARKED - .1, goal_y, .3), .45)
        drop = clamp(u / .45); up = ease((u - 1.3) / .9); pin.location = (PARKED, goal_y, .1 + 5 * (1 - drop) ** 2 + .62 * up + .03 * math.sin(u * 3)); pin.rotation_euler.z = math.radians(-35 + 6 * math.sin(u * 2)); shine.default_value = .5 * (1 - clamp((u - 2) / .6))
    else:
        i, clip, u = shot_of(t - 9.5); shot.image = D.images.load(os.path.join(SCREENS, clip), check_existing=True); s = t - 9.5
        SUN.rotation_euler = (math.radians(50), 0, math.radians(-38))
        def around(o, a): place(o, Q.x + math.cos(a) * 3.28 + math.cos(a) * .52, Q.y + math.sin(a) * 3.8, math.degrees(a) + 180)
        for o, a in ring: around(o, a + s * .42)
        around(hero, -2.2 + s * .42)
        k = 1 - (1 - u) ** 1.7; az0, az1, el, d0, d1, lens = ((-30, -20, 5.5, 13.6, 13.0, 50), (24, 17, 9, 13.6, 13.1, 50), (-26, -15, 11, 13.4, 13.0, 50), (17, 9, 5, 13.5, 12.8, 50))[i]
        az, d = math.radians(mix(az0, az1, k)), mix(d0, d1, k); e = math.radians(el); to = Q + Vector((0, 0, 3.0)); at = to + Vector((math.sin(az) * math.cos(e), -math.cos(az) * math.cos(e), math.sin(e))) * d
        look(at, to, lens, Q + Vector((0, -.2, 2.9)), .16)
    bpy.context.view_layer.update()
    return [[c.x, 1 - c.y] for c in (world_to_camera_view(S, C, phone.matrix_world @ Vector((x * SW / 2, -.427, z * SH / 2))) for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1)))]

S.render.engine = 'CYCLES'; c = S.cycles; c.samples = SAMPLES; c.use_adaptive_sampling = False; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.max_bounces = 4; c.sample_clamp_indirect = 6; c.seed = 3; c.caustics_reflective = c.caustics_refractive = False
S.render.use_persistent_data = True; S.render.resolution_x = WIDTH; S.render.resolution_y = WIDTH * 16 // 9; S.view_settings.view_transform = 'Khronos PBR Neutral'; S.view_settings.exposure = -.35
S.render.image_settings.file_format = 'JPEG'; S.render.image_settings.quality = 96
os.makedirs(OUT, exist_ok=True)
json.dump([pose(n - n % 2) for n in range(228, 600)], open(f'{OUT}/corners.json', 'w'))
for part in FRAMES.split(','):
    r, _, step = part.partition(':'); a, _, b = r.partition('-')
    for n in range(int(a), int(b or a) + 1, int(step or 1)):
        t = time.time(); pose(n); S.render.filepath = f'{OUT}/{n:05d}.jpg'; bpy.ops.render.render(write_still=True); print('##', n, round(time.time() - t, 1), flush=True)
