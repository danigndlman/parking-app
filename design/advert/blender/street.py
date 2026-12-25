"""The street of the advert, path traced: python street.py <assets> <out> <width> <samples> <frames, such as 0-47,96,110:4-226>.
24 frames a second. Where the assets come from: ../sound/SOURCES.md and SOURCES.md here."""
import bpy, glob, math, random, sys, time
import numpy as np
from mathutils import Matrix, Vector

A, OUT, WIDTH, SAMPLES, FRAMES = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
FPS = 24; BAY = 5.9; LANE = 1.35; PARKED = 4.15; KERB = 5.3; GAP = 7; GOAL = (GAP + .5) * BAY
random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene; D = bpy.data
clamp = lambda x, a=0., b=1.: min(b, max(a, x))
mix = lambda a, b, t: a + (b - a) * t
ease = lambda t: (lambda t: t * t * (3 - 2 * t))(clamp(t))

def material(name, color=(1, 1, 1), rough=.5, metal=0., coat=0., emit=None, strength=0.):
    m = D.materials.new(name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = (*color, 1); p.inputs['Roughness'].default_value = rough; p.inputs['Metallic'].default_value = metal; p.inputs['Coat Weight'].default_value = coat; p.inputs['Coat Roughness'].default_value = .03
    if emit: p.inputs['Emission Color'].default_value = (*emit, 1); p.inputs['Emission Strength'].default_value = strength
    return m
def image(path, data=False):
    i = D.images.load(path, check_existing=True)
    if data: i.colorspace_settings.name = 'Non-Color'
    return i
def box(name, size, at, mat, tile=None):
    x, y, z = (v / 2 for v in size); v = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    me = D.meshes.new(name); me.from_pydata(v, [], f)
    if tile:  # box mapping in metres
        uv = me.uv_layers.new()
        for poly in me.polygons:
            n = poly.normal
            for li in poly.loop_indices:
                c = me.vertices[me.loops[li].vertex_index].co + Vector(at)
                uv.data[li].uv = ((c.y if abs(n.x) > .5 else c.x) / tile[0], (c.z if abs(n.z) < .5 else c.y) / tile[1])
    me.materials.append(mat); o = D.objects.new(name, me); o.location = at; S.collection.objects.link(o); return o

# Sky: a real street in Warsaw just after sunset, darkened.
w = D.worlds.new('w'); S.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes['Background']
e = nt.nodes.new('ShaderNodeTexEnvironment'); e.image = image(glob.glob(f'{A}/z_h*/modern_evening_street/*_2k.hdr')[0]); mp = nt.nodes.new('ShaderNodeMapping'); tc = nt.nodes.new('ShaderNodeTexCoord')
nt.links.new(tc.outputs['Generated'], mp.inputs['Vector']); nt.links.new(mp.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], bg.inputs[0]); mp.inputs['Rotation'].default_value[2] = 2.2; bg.inputs[1].default_value = .55

# Wet asphalt.
road = material('road'); nt = road.node_tree; p = nt.nodes['Principled BSDF']; N = nt.nodes.new; L = nt.links.new
uv = N('ShaderNodeTexCoord'); m1 = N('ShaderNodeMapping'); m1.inputs['Scale'].default_value = (.17, .17, 1); L(uv.outputs['Object'], m1.inputs[0]); T = {}
for k, data in (('Color', 0), ('Roughness', 1), ('NormalGL', 1)):
    T[k] = N('ShaderNodeTexImage'); T[k].image = image(f'{A}/z_road/Road012B/2K-JPG/Road012B_2K-JPG_{k}.jpg', data); L(m1.outputs[0], T[k].inputs[0])
noise = N('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value = .55; noise.inputs['Detail'].default_value = 4; L(uv.outputs['Object'], noise.inputs['Vector'])
wet = N('ShaderNodeMapRange'); wet.inputs['From Min'].default_value = .42; wet.inputs['From Max'].default_value = .62; L(noise.outputs[0], wet.inputs[0])
dark = N('ShaderNodeMix'); dark.data_type = 'RGBA'; dark.blend_type = 'MULTIPLY'; dark.inputs[0].default_value = 1; dark.inputs[7].default_value = (.32, .33, .36, 1); L(T['Color'].outputs[0], dark.inputs[6]); L(dark.outputs[2], p.inputs['Base Color'])
rg = N('ShaderNodeMapRange'); rg.inputs['To Min'].default_value = .1; rg.inputs['To Max'].default_value = .42; L(wet.outputs[0], rg.inputs[0]); L(rg.outputs[0], p.inputs['Roughness'])
nm = N('ShaderNodeNormalMap'); ns = N('ShaderNodeMapRange'); ns.inputs['To Min'].default_value = .08; ns.inputs['To Max'].default_value = .7; L(wet.outputs[0], ns.inputs[0]); L(ns.outputs[0], nm.inputs['Strength']); L(T['NormalGL'].outputs[0], nm.inputs['Color']); L(nm.outputs[0], p.inputs['Normal'])
box('road', (2 * KERB, 320, .2), (0, 60, -.1), road)
white = material('line', (.75, .76, .78), .35); paint = material('paint line', (.8, .8, .8), .4)
for i in range(-14, 40): box('dash', (.13, 2.2, .006), (0, i * 5.2, .003), paint)
stone = material('stone', (.22, .22, .24), .55); blue = material('kerb blue', (.012, .1, .5), .35, coat=.4); chalk = material('kerb white', (.72, .73, .75), .4, coat=.3)
for side in (1, -1):
    box('pavement', (7, 320, .3), (side * (KERB + 3.62), 60, 0), stone)
    for i in range(-40, 110): box('kerb', (.24, .985, .34), (side * (KERB + .12), i + .5, 0), blue if i % 2 else chalk)

# Buildings with lit windows, shop windows below.
def facade(n, strength):
    m = material('facade' + n); nt = m.node_tree; p = nt.nodes['Principled BSDF']
    for k, socket, data in (('Color', 'Base Color', 0), ('Roughness', 'Roughness', 1), ('Emission', 'Emission Color', 0)):
        f = f'{A}/z_fac/Facade{n}/1K-JPG/Facade{n}_1K-JPG_{k}.jpg'
        if glob.glob(f): t = nt.nodes.new('ShaderNodeTexImage'); t.image = image(f, data); nt.links.new(t.outputs[0], p.inputs[socket])
    p.inputs['Emission Strength'].default_value = strength; return m
walls = [(facade('018B', .5), (14, 14)), (facade('012', 2.5), (30, 30)), (facade('021B', 1.4), (22, 22)), (facade('023C', 1.4), (20, 20)), (facade('020B', .45), (14, 14))]
shops = []
for k in range(15):  # shop windows look into photographed rooms
    n = ['comfy_cafe', 'decor_shop', 'gear_store', 'cinema_lobby', 'hotel_room'][k % 5]; m = material(f'shop{k}', (.01, .01, .01), .15); nt = m.node_tree; p = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = image(f'{A}/z_in/{n}/{n}_1k.hdr'); g = nt.nodes.new('ShaderNodeTexCoord'); q = nt.nodes.new('ShaderNodeSeparateXYZ'); j = nt.nodes.new('ShaderNodeCombineXYZ'); mp = nt.nodes.new('ShaderNodeMapping')
    nt.links.new(g.outputs['Generated'], q.inputs[0]); nt.links.new(q.outputs[1], j.inputs[0]); nt.links.new(q.outputs[2], j.inputs[1]); nt.links.new(j.outputs[0], mp.inputs[0]); mp.inputs['Scale'].default_value = (.17, .27, 1); mp.inputs['Location'].default_value = (random.random(), .36, 0)
    nt.links.new(mp.outputs[0], t.inputs[0]); nt.links.new(t.outputs[0], p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value = 1.5; shops.append(m)
frame_mat = material('frame', (.02, .025, .035), .4)
for side in (1, -1):
    y = -70
    while y < 190:
        n = random.uniform(11, 19); h = random.uniform(13, 27); m, tile = random.choice(walls); x = side * (KERB + 11.2 + random.uniform(0, .7))
        box('house', (8, n - .3, h), (x, y + n / 2, h / 2 + 3.6), m, tile); box('base', (7.8, n, 3.7), (x + side * .2, y + n / 2, 1.85), frame_mat)
        k = y + .8; shown = None
        while k < y + n - 2:
            wide = random.uniform(2.2, 4.2)
            if random.random() < .85: box('shop', (.1, wide, 2.5), (x - side * 3.86, k + wide / 2, 1.7), pick := random.choice([m for m in shops if m is not shown])); shown = pick
            k += wide + random.uniform(.25, .7)
        y += n
# Street lamps.
pole = material('pole', (.03, .035, .045), .35, .6); bulb = material('bulb', (0, 0, 0), emit=(1, .66, .34), strength=60)
for i in range(-4, 13):
    side = 1 if i % 2 else -1; y = i * 13.5 + 4; x = side * (KERB + .7)
    bpy.ops.mesh.primitive_cylinder_add(radius=.06, depth=6.4, location=(x, y, 3.2)); bpy.context.object.data.materials.append(pole)
    box('arm', (1.5, .07, .07), (x - side * .7, y, 6.4), pole); box('bulb', (.5, .16, .04), (x - side * 1.3, y, 6.34), bulb)
    l = D.lights.new('lamp', 'AREA'); l.energy = 420; l.color = (1, .68, .38); l.shape = 'RECTANGLE'; l.size = .7; l.size_y = .35; o = D.objects.new('lamp', l); o.location = (x - side * 1.3, y, 6.28); S.collection.objects.link(o)

def load(path):
    before = set(S.objects); bpy.ops.import_scene.gltf(filepath=path); return [o for o in S.objects if o not in before]
# Parked cars.
models = []
for name, tint, height in (('black-sedan-car', None, 1.47), ('blue-sedan-car', None, 1.45), ('champagne-luxury-sedan', None, 1.47), ('blue-sedan-car', (.55, .56, .58), 1.45), ('black-sedan-car', (3.2, 3.3, 3.5), 1.47), ('champagne-luxury-sedan', (.5, .12, .1), 1.47)):
    new = load(f'{A}/mint/{name}.glb'); o = next(x for x in new if x.type == 'MESH'); bpy.context.view_layer.update()
    me = o.data; me.transform(o.matrix_world); c = [v.co for v in me.vertices]; lo = [min(v[i] for v in c) for i in range(3)]; hi = [max(v[i] for v in c) for i in range(3)]; s = 4.65 / (hi[1] - lo[1])
    for v in me.vertices: v.co = ((v.co.x - (lo[0] + hi[0]) / 2) * s * .97, (v.co.y - (lo[1] + hi[1]) / 2) * s, (v.co.z - lo[2]) * s)
    for x in new: D.objects.remove(x)
    m = me.materials[0].copy(); me.materials[0] = m; p = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    for l in list(p.inputs['Roughness'].links): m.node_tree.links.remove(l)
    p.inputs['Roughness'].default_value = .32; p.inputs['Coat Weight'].default_value = 1; p.inputs['Coat Roughness'].default_value = .04
    if tint:
        src = p.inputs['Base Color'].links[0].from_socket; hs = m.node_tree.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value = .1; mu = m.node_tree.nodes.new('ShaderNodeMix'); mu.data_type = 'RGBA'; mu.blend_type = 'MULTIPLY'; mu.inputs[0].default_value = 1; mu.inputs[7].default_value = (*tint, 1)
        m.node_tree.links.new(src, hs.inputs['Color']); m.node_tree.links.new(hs.outputs[0], mu.inputs[6]); m.node_tree.links.new(mu.outputs[2], p.inputs['Base Color'])
    models.append(me)
for side in (1, -1):
    last = -1
    for i in range(-11, 24):
        if side > 0 and i in (GAP, GAP + 1): continue
        k = random.choice([j for j in range(len(models)) if j != last]); last = k
        o = D.objects.new('parked', models[k]); o.location = (side * (PARKED + random.uniform(-.08, .1)), (i + .5) * BAY + random.uniform(-.25, .25), 0); o.rotation_euler[2] = (math.pi if side > 0 else 0) + random.uniform(-.02, .02); S.collection.objects.link(o)

# The hero car.
new = load(f'{A}/CarConcept.glb'); bpy.context.view_layer.update()
hero = D.objects.new('hero', None); S.collection.objects.link(hero)
body = material('hero paint', (1., .36, .012), .28, .25, 1.); trim = material('hero trim', (.012, .013, .016), .3, 0, .6); cloth = material('hero seats', (.03, .032, .04), .6)
plate = material('plate', (.85, .5, .02), .4); tyre = material('tyre', (.012, .012, .013), .75)
brake = material('brake', (.2, 0, 0), .3, emit=(1, .02, .01), strength=6.); front = material('front', (.8, .8, .8), .2, emit=(.92, .96, 1), strength=45.)
for m in D.materials: pass
names = {}
for o in new:
    if o.type != 'MESH': continue
    for slot in o.material_slots:
        n = slot.material.name; names.setdefault(n, []).append(o.name)
        slot.link = 'DATA'
        if n.startswith('Paint 1'): slot.material = body
        elif n.startswith('Paint 2'): slot.material = trim
        elif 'Carmine' in n: slot.material = cloth
        elif n.startswith('License'): slot.material = plate
        elif n.startswith('Tire') or n.startswith('Tyre'): slot.material = tyre
        elif n.startswith('Brakelight'): slot.material = brake
        elif n.startswith('Headlight'): slot.material = front
print('materials', {k: v[:3] for k, v in names.items()}, flush=True)
spins = []
wheels = [o for o in new if o.type == 'MESH' and (o.parent is None or o.parent.type != 'MESH' or not any(k in o.name for k in ('Body', 'Interior', 'Engine'))) and abs((o.matrix_world @ (sum((Vector(c) for c in o.bound_box), Vector()) / 8)).x) > .75 and max(o.dimensions) < .85 and not any(k in o.name for k in ('Body', 'Interior', 'Engine', 'Axle', 'License'))]
centres = {}
for o in wheels:
    c = o.matrix_world @ (sum((Vector(c) for c in o.bound_box), Vector()) / 8); centres.setdefault((c.x > 0, c.y > 0), []).append((o, c))
for key, items in centres.items():
    tyre_mesh = max(items, key=lambda i: max(i[0].dimensions))[0]; pts = np.array([tyre_mesh.matrix_world @ v.co for v in tyre_mesh.data.vertices]); mid = (pts.min(0) + pts.max(0)) / 2
    axle = np.linalg.svd(pts - pts.mean(0), full_matrices=False)[2][2]; axle *= np.sign(axle[0]); steer = Matrix.Translation(mid) @ Matrix.Rotation(-math.atan2(axle[1], axle[0]), 4, 'Z') @ Matrix.Translation(-mid)
    print('steer', round(math.degrees(math.atan2(axle[1], axle[0])), 1), 'radius', np.ptp(pts, 0).round(3), flush=True)
    for o, c in items: o.matrix_world = steer @ o.matrix_world  # the model comes with its front wheels turned
    bpy.context.view_layer.update()
    e = D.objects.new('spin', None); e.location = mid; S.collection.objects.link(e); bpy.context.view_layer.update(); spins.append(e)
    for o, c in items:
        if 'Pad' in o.name: continue
        mw = o.matrix_world.copy(); o.parent = e; o.matrix_parent_inverse = e.matrix_world.inverted(); o.matrix_world = mw
print('wheels', [(k, len(v)) for k, v in centres.items()], flush=True)
bpy.context.view_layer.update()
low = min((o.matrix_world @ v.co).z for o, _ in sum(centres.values(), []) for v in o.data.vertices)
turn = D.objects.new('turn', None); S.collection.objects.link(turn); turn.parent = hero; turn.rotation_euler[2] = math.pi; turn.location.z = -low
for o in [o for o in new + spins if o.parent is None]: o.parent = turn
for side in (1, -1):
    l = D.lights.new('beam', 'SPOT'); l.energy = 900; l.color = (.9, .95, 1); l.spot_size = 1.25; l.spot_blend = .7; l.shadow_soft_size = .06; o = D.objects.new('beam', l); o.location = (side * .72, 2.2, .66); o.rotation_euler = (math.radians(82), 0, 0); o.parent = hero; S.collection.objects.link(o)
# The free space, drawn as a line of light.
glow = material('glow', (0, 0, 0), emit=(.06, 1, .42), strength=0.); GLOW = glow.node_tree.nodes['Principled BSDF'].inputs['Emission Strength']
x0, x1, y0, y1 = PARKED - 1.12, PARKED + 1.0, GOAL - 2.75, GOAL + 2.75
for size, at in (((.07, y1 - y0, .012), (x0, GOAL, .012)), ((.07, y1 - y0, .012), (x1, GOAL, .012)), ((x1 - x0, .07, .012), ((x0 + x1) / 2, y0, .012)), ((x1 - x0, .07, .012), ((x0 + x1) / 2, y1, .012))): box('glow', size, at, glow)

cam = D.objects.new('cam', D.cameras.new('cam')); S.collection.objects.link(cam); S.camera = cam; cam.data.dof.use_dof = True; cam.data.sensor_fit = 'VERTICAL'; cam.data.sensor_height = 36
def look(at, to, lens, focus, stop): cam.location = at; cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = lens; cam.data.dof.focus_distance = (Vector(focus) - Vector(at)).length; cam.data.dof.aperture_fstop = stop

def park(u):
    t = 1 - (1 - clamp(u)) ** 2.3; y = mix(GOAL - 15, GOAL, t); side = lambda v: mix(LANE, PARKED - .02, ease((v - GOAL + 10.2) / 8.6))
    return side(y), y, math.atan2(side(y - .15) - side(y + .15), .3)
def pose(f):
    t = f / FPS
    if t < 2:  # beside the car, along the parked ones
        y = -14 + t * 7.5; car = (LANE, y, 0); lamp = 5
        look((-1.75, y + 9.6 - t * .5, .62), (LANE - .55, y + .4, .98), 57, (LANE - .4, y + 2, .7), 1.4)
    elif t < 4:  # from above: every place is taken
        u = t - 2; y = 2 + u * 7.5; car = (LANE, y, 0); lamp = 5
        look((-.2, y - 9.5 + u * .5, 12.6 - u * .5), (.35, y + 3.6, 0), 40, (LANE, y, .8), 1.4)
    elif t < 6:  # behind it, and it slows down
        u = t - 4; y = 17 + 6.8 * u - 1.45 * u * u; car = (LANE, y, 0); lamp = 6 + 60 * ease((u - .7) / .25)
        look((LANE - 1.7, y - 9.4 + u * .5, .8), (LANE - .3, y, 1.15), 52, (LANE, y - 2.1, .7), 1.4)
    else:
        u = t - 6; car = park((u - .1) / 2.5); lamp = 5 + 55 * ease((u - 1.1) / .3) * (1 - ease((u - 2.9) / .3)); a = ease(u / 3.5)
        look((mix(-3.9, -3.5, a), mix(GOAL + 10.4, GOAL + 8.6, a), mix(3.2, 1.5, a)), (mix(2.9, 3.35, a), mix(GOAL - .6, GOAL + 1., a), mix(.7, 1.0, a)), mix(42, 44, a), (mix(3.4, car[0] - .4, ease(u / 1.2)), mix(GOAL, car[1] + 1.6, ease(u / 1.2)), .6), 1.1)
    GLOW.default_value = 0 if t < 6 else 14 * ease(u / .25)
    brake.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = lamp
    hero.location = (car[0], car[1], 0); hero.rotation_euler[2] = car[2]
    for s in spins: s.rotation_euler[0] = car[1] / .36
def key(f):
    pose(f)
    for o in [hero, cam] + spins:
        o.keyframe_insert('location', frame=f); o.keyframe_insert('rotation_euler', frame=f)

for m in D.materials:
    if m.name.startswith(('facade', 'shop', 'bulb')): m.cycles.emission_sampling = 'NONE'
S.render.engine = 'CYCLES'; C = S.cycles; C.samples = SAMPLES; C.use_adaptive_sampling = True; C.adaptive_threshold = .03; C.use_denoising = True; C.denoiser = 'OPENIMAGEDENOISE'; C.max_bounces = 4; C.diffuse_bounces = 1; C.glossy_bounces = 3; C.transmission_bounces = 3; C.transparent_max_bounces = 6; C.sample_clamp_indirect = 4; C.caustics_reflective = C.caustics_refractive = False; C.use_light_tree = False
S.render.use_persistent_data = True; S.render.use_motion_blur = True; S.render.motion_blur_shutter = .5
S.render.resolution_x = WIDTH; S.render.resolution_y = WIDTH * 16 // 9; S.render.fps = FPS; S.render.image_settings.file_format = 'JPEG'; S.render.image_settings.quality = 96
S.view_settings.view_transform = 'AgX'; S.view_settings.look = 'AgX - Medium High Contrast'; S.view_settings.exposure = .35
CUTS = [0, 48, 96, 144, 228]
frames = []
for part in FRAMES.split(','):
    step = 1
    if ':' in part: part, step = part.split(':')
    a, _, b = part.partition('-'); frames += range(int(a), int(b or a) + 1, int(step))
for f in frames:
    t = time.time()
    for o in [hero, cam] + spins: o.animation_data_clear()
    lo = max(c for c in CUTS if c <= f)  # no blur across a cut
    for k in (f - 1, f + 1, f): key(k) if k >= lo and k < CUTS[CUTS.index(lo) + 1] else None
    S.frame_set(f); S.render.filepath = f'{OUT}/{f:05d}.jpg'; bpy.ops.render.render(write_still=True); print('##', f, round(time.time() - t, 1), flush=True)
