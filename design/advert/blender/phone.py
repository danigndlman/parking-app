"""The phone of the advert, path traced: python phone.py <screens> <out> <width> <samples> <frames, such as 0-371:2>.
Frame 0 is second 9.5 of the advert, 24 frames a second. The screen is left dark for the camera, though it lights the
floor; `corners.json` says where it is in every frame, and advert.js lays the real recording there."""
import bpy, json, math, os, sys, time
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

SCREENS, OUT, WIDTH, SAMPLES, FRAMES = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
FPS = 24; W, H, R = 7.16, 14.96, 1.17; EDGE = .27  # centimetres
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene; D = bpy.data
mix = lambda a, b, t: a + (b - a) * t

def material(name, color, rough=.4, metal=0., coat=0.):
    m = D.materials.new(name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']
    for k, v in (('Base Color', (*color, 1)), ('Roughness', rough), ('Metallic', metal), ('Coat Weight', coat), ('Coat Roughness', .02)): p.inputs[k].default_value = v
    return m, p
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
        ring = outline(w - 2 * inset, h - 2 * inset, r - inset * .8); n = len(ring); v += [(x, y, z) for x, z in ring]
    for k in range(len(rings) - 1):
        for i in range(n): j = (i + 1) % n; f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    f.append(tuple(range(n))); f.append(tuple((len(rings) - 1) * n + i for i in reversed(range(n))))
    me = D.meshes.new(name); me.from_pydata(v, [], f); me.materials.append(mat); me.update()
    for q in me.polygons: q.use_smooth = len(q.vertices) == 4
    o = D.objects.new(name, me); o.parent = parent; S.collection.objects.link(o); return o

phone = D.objects.new('phone', None); S.collection.objects.link(phone)
frame, _ = material('titanium', (.3, .33, .38), .24, 1.); black, _ = material('black glass', (.002, .002, .003), .08, 0, 1.)
slab('body', W, H, R, -.40, .40, .16, frame, phone)
slab('glass', W - .14, H - .14, R - .07, -.425, 0, .05, black, phone)
for x, z, h in ((W / 2, 2.6, 1.9), (-W / 2, 3.3, 1.15), (-W / 2, 1.9, 1.15), (-W / 2, 4.75, .6)): slab('button', .14, h, .06, -.13, .13, .04, frame, phone).location = (x, 0, z)

# The screen: dark glass for the camera, light for everything else.
SW, SH = W - 2 * EDGE, H - 2 * EDGE
glow, p = material('screen', (.001, .001, .002), .08, 0, 1.); nt = glow.node_tree
tex = nt.nodes.new('ShaderNodeTexImage'); path = nt.nodes.new('ShaderNodeLightPath'); inv = nt.nodes.new('ShaderNodeMath'); inv.operation = 'MULTIPLY_ADD'; inv.inputs[1].default_value = -1.6; inv.inputs[2].default_value = 1.6
nt.links.new(path.outputs['Is Camera Ray'], inv.inputs[0]); nt.links.new(inv.outputs[0], p.inputs['Emission Strength']); nt.links.new(tex.outputs[0], p.inputs['Emission Color'])
pts = outline(SW, SH, R - EDGE); me = D.meshes.new('screen'); me.from_pydata([(x, -.427, z) for x, z in pts], [], [tuple(range(len(pts)))]); me.materials.append(glow)
uv = me.uv_layers.new()
for li in me.loops: c = me.vertices[li.vertex_index].co; uv.data[li.index].uv = (c.x / SW + .5, c.z / SH + .5)
screen = D.objects.new('screen', me); screen.parent = phone; S.collection.objects.link(screen)

# A dark blue studio: a polished floor that curves up into the wall behind.
floor, p = material('studio', (.006, .022, .075), .2, 0, .35)
v = []; f = []; prof = [(-90, 0), (26, 0)] + [(26 + 22 * math.sin(a), 22 - 22 * math.cos(a)) for a in [math.pi / 2 * i / 16 for i in range(1, 17)]] + [(48, 120)]
for y, z in prof: v += [(-140, y, z), (140, y, z)]
for i in range(len(prof) - 1): f.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
wall, _ = material('wall', (.006, .022, .075), 1)
me = D.meshes.new('floor'); me.from_pydata(v, [], f); me.materials.append(floor); me.materials.append(wall)
for q in me.polygons: q.use_smooth = True; q.material_index = 1 if q.index else 0
S.collection.objects.link(D.objects.new('floor', me))

only = D.collections.new('only the phone')
for o in S.collection.objects:
    if o.parent is phone: only.objects.link(o)
def light(name, size, at, to, power, color, on_all=False):
    l = D.lights.new(name, 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = size; l.energy = power; l.color = color
    o = D.objects.new(name, l); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); S.collection.objects.link(o); o.visible_glossy = not on_all
    if not on_all: o.light_linking.receiver_collection = only
light('softbox', (16, 26), (-26, -16, 30), (0, 0, 8), 26000, (.9, .95, 1))
light('edge', (3, 30), (20, 9, 13), (0, 0, 8), 15000, (.55, .75, 1))
light('orange edge', (2.4, 26), (-19, 12, 10), (0, 0, 7), 9000, (1, .42, .1))
light('wall', (40, 8), (0, 18, 1), (0, 46, 26), 26000, (.05, .25, 1), True)
light('top', (30, 30), (-14, -10, 60), (0, 0, 0), 36000, (.6, .75, 1), True)
w = D.worlds.new('w'); S.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.004, .01, .03, 1)

cam = D.cameras.new('cam'); cam.sensor_fit = 'VERTICAL'; cam.sensor_height = 36; C = D.objects.new('cam', cam); S.collection.objects.link(C); S.camera = C
# clip, seconds, then from -> to: turn of the camera round the phone, its height angle, distance, what it looks at, lens; lean of the phone
SHOTS = [
    ('lobby/b0100.jpg', 3.5, (-46, 5, 37, (.3, 0, 8.8), 62), (-17, 7, 39, (0, 0, 9), 62), 0),
    ('cities/0120.jpg', 4, (32, 16, 42, (0, 0, 9.3), 62), (13, 9, 38, (0, 0, 9), 62), 0),
    ('drive/0100.jpg', 4, (-34, 26, 33, (0, 0, 9), 62), (-20, 14, 38, (0, 0, 9), 62), 0),
    ('report/b0100.jpg', 4, (24, 3, 41, (0, 0, 9), 62), (5, 5, 37, (0, 0, 8.9), 62), 0),
]
def pose(n):
    t = n / FPS
    for clip, long, a, b, lean in SHOTS:
        if t < long - 1e-6: break
        t -= long
    u = t / long; u = 1 - (1 - u) ** 1.7  # starts at speed and settles
    az, el, dist, lens = (mix(a[i], b[i], u) for i in (0, 1, 2, 4)); at = Vector([mix(p, q, u) for p, q in zip(a[3], b[3])])
    az, el = math.radians(az), math.radians(el)
    C.location = at + Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))) * dist
    C.rotation_euler = (at - C.location).to_track_quat('-Z', 'Y').to_euler(); cam.lens = lens
    phone.location = (0, 0, H / 2 + .02); phone.rotation_euler = (math.radians(lean), 0, 0)
    tex.image = D.images.load(os.path.join(SCREENS, clip), check_existing=True)
    bpy.context.view_layer.update()
    return [[c.x, 1 - c.y] for c in (world_to_camera_view(S, C, phone.matrix_world @ Vector((x * SW / 2, -.427, z * SH / 2))) for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1)))]

S.render.engine = 'CYCLES'; c = S.cycles; c.samples = SAMPLES; c.use_adaptive_sampling = False; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.max_bounces = 4; c.sample_clamp_indirect = 6; c.seed = 3
S.render.use_persistent_data = True; S.render.resolution_x = WIDTH; S.render.resolution_y = WIDTH * 16 // 9; S.view_settings.view_transform = 'AgX'; S.view_settings.look = 'AgX - Medium High Contrast'
S.render.image_settings.file_format = 'JPEG'; S.render.image_settings.quality = 96
os.makedirs(OUT, exist_ok=True)
json.dump([pose(n) for n in range(int(FPS * sum(s[1] for s in SHOTS)))], open(f'{OUT}/corners.json', 'w'))
for part in FRAMES.split(','):
    r, _, step = part.partition(':'); a, _, b = r.partition('-')
    for n in range(int(a), int(b or a) + 1, int(step or 1)):
        t = time.time(); pose(n); S.render.filepath = f'{OUT}/{n:05d}.jpg'; bpy.ops.render.render(write_still=True); print('##', n, round(time.time() - t, 1), flush=True)
