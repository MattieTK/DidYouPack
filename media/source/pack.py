import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
HERE = os.path.dirname(os.path.abspath(__file__))
reset(); random.seed(1)
body_m = leather('body', (.060, .020, .007), (.20, .078, .026)); flap_m = leather('flap', (.085, .030, .010), (.30, .125, .042))
strap_m = leather('strap', (.022, .009, .004), (.075, .030, .012), 1.6)
gold = metal('gold', (1., .47, .07), .14, .36, .08); brass = metal('brass', (.86, .50, .16)); iron = metal('iron', (.32, .32, .34), .3, .5)
thread = flat('stitch', (.62, .47, .28), .8)
A, B, H, N = 1.32, .74, 1.12, 3.6   # half width, depth, height; squareness
CZ = 1.72

def surf(d, k=1., grow=0.):
    d = Vector(d).normalized(); r = (abs(d.x / A) ** N + abs(d.y / B) ** N + abs(d.z / H) ** N) ** (-1 / N)
    p = d * r * k; n = Vector((math.copysign(abs(p.x / A) ** (N - 1) / A, p.x), math.copysign(abs(p.y / B) ** (N - 1) / B, p.y), math.copysign(abs(p.z / H) ** (N - 1) / H, p.z))).normalized()
    sag = .05 * noise.noise(p * 1.5 + Vector((3, 1, 7))) + .016 * noise.noise(p * 5)
    return p + n * (grow + sag), n

def at(x, ang, grow):  # a point over the front at a fixed x; ang 0 = front, 90 = top
    c = max(1e-4, 1 - abs(x / A) ** N); u, w = math.cos(ang), math.sin(ang)
    r = (abs(u / B) ** N + abs(w / H) ** N) ** (-1 / N) * c ** (1 / N)
    return surf((x, -u * r, w * r), 1, grow)

def shell(name, keep, grow, thick, mat, n=150):
    me = D.meshes.new(name); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=n, use_grid_fill=True)
    for v in bm.verts:
        q = Vector([math.tan(c * math.pi / 4) for c in v.co]); v.co = surf((q.x * A, q.y * B, q.z * H), 1, grow)[0]
    if keep: bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context='FACES')
    if keep:
        for v in bm.verts:
            if v.is_boundary and v.co.y < -.1 and abs(v.co.x) < 1.25: v.co = solve(v.co.x, edge(v.co.x), grow)[0]
            elif v.is_boundary and v.co.y > 0: v.co.z = .62
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = obj(name, me, mat); o.location.z = CZ
    if thick:
        sm = o.modifiers.new('smooth', 'CORRECTIVE_SMOOTH'); sm.iterations = 4; sm.smooth_type = 'LENGTH_WEIGHTED'; o.modifiers.remove(sm)
        m = o.modifiers.new('solid', 'SOLIDIFY'); m.thickness = thick; m.offset = 1; bevel(o, .018, 3)
    return o
edge = lambda x: -.20 - .22 * max(0, 1 - (x / 1.05) ** 2)   # the flap's lower edge dips in the middle
def solve(x, z, grow):
    lo, hi = -1.2, 1.5
    for _ in range(40):
        mid = (lo + hi) / 2
        if at(x, mid, grow)[0].z < z: lo = mid
        else: hi = mid
    return at(x, lo, grow)
shell('body', None, 0, 0, body_m)
shell('flap', lambda c: (c.y < .0 and c.z > edge(c.x)) or (c.y >= 0 and c.z > .62), .035, .05, flap_m)

# stitches along the flap's edge
xs = [-1.16 + 2.32 * i / 400 for i in range(401)]; path = [solve(x, edge(x) + .085, .088)[0] for x in xs]
acc, last = 0, path[0]; run = []
for p in path[1:]:
    acc += (p - last).length; last = p; run.append((acc, p))
step = .088; k = 0
while (k + .62) * step < acc:
    seg = [p for a, p in run if k * step <= a <= (k + .62) * step]
    if len(seg) > 1: tube('st', [seg[0], seg[-1]], .013, thread, 3).location.z = CZ
    k += 1

def strap(x, a0, a1, w, grow, mat=strap_m, thick=.045, n=120):
    v, f = [], []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        for s in (-1, -.5, 0, .5, 1): v.append(at(x + s * w / 2, a, grow)[0])
    for i in range(n):
        for j in range(4): q = i * 5 + j; f.append((q, q + 1, q + 6, q + 5))
    o = mesh('strap', v, f, mat); o.location.z = CZ
    m = o.modifiers.new('solid', 'SOLIDIFY'); m.thickness = thick; m.offset = 0; bevel(o, .014, 3); return o
def frame_at(o, p, n, up=Vector((0, 0, 1))):
    z = n.normalized(); x = up.cross(z).normalized(); y = z.cross(x)
    o.matrix_world = Matrix.Translation(p + Vector((0, 0, CZ))) @ Matrix((x, y, z)).transposed().to_4x4()
def rrect(w, h, r, n=8):
    pts = []
    for cx, cy, a0 in ((w - r, h - r, 0), (-w + r, h - r, 90), (-w + r, -h + r, 180), (w - r, -h + r, 270)):
        for i in range(n + 1): a = math.radians(a0 + 90 * i / n); pts.append((cx + r * math.cos(a), cy + r * math.sin(a), 0))
    return pts
for x in (-.78, .78):
    strap(x, -1.15, 1.9, .24, .115)
    p, n = solve(x, edge(x) - .13, .16)
    b = tube('buckle', rrect(.185, .15, .05), .034, brass, 6, True); frame_at(b, p, n)
    t = tube('prong', [(0, .15, .01), (0, .02, .045), (0, -.15, .03)], .021, brass, 5); frame_at(t, p, n)
    p2, n2 = solve(x, edge(x) + .12, .165); l = tube('loop', rrect(.15, .04, .02), .024, strap_m, 4, True); frame_at(l, p2, n2)
# side pockets
for s in (-1, 1):
    me = D.meshes.new('pocket'); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=40, use_grid_fill=True)
    for v in bm.verts:
        q = Vector([math.tan(c * math.pi / 4) for c in v.co]).normalized(); r = sum(abs(c) ** 3.2 for c in q) ** (-1 / 3.2); p = q * r
        v.co = Vector((p.x * .27, p.y * .42, p.z * .58)); v.co *= 1 + .05 * noise.noise(v.co * 3 + Vector((s * 5, 0, 0)))
    bm.to_mesh(me); bm.free(); o = obj('pocket', me, body_m); o.location = (s * 1.45, -.05, CZ - .36)
# bedroll strapped underneath
cloth = M('wool'); cn = cloth.noise(3, 8, .7)
cloth.col(cloth.ramp(cn, [(.3, (.020, .060, .070)), (.7, (.055, .15, .165))])).set(Roughness=.95, Sheen_Weight=.5)
cloth.bump([(cn, .4, .05), (cloth.noise(60, 4, .7), .5, .012)])
R = .40; zc = .41
for side in (0,):
    v, f, n, m = [], [], 90, 56
    for i in range(m + 1):
        x = -1.62 + 3.24 * i / m; t = abs(x) / 1.62; r = R * (1 - .10 * t ** 8) * (1 - .10 * sum(math.exp(-((x - q) / .09) ** 2) for q in (-.78, .78)))
        for j in range(n): a = 2 * math.pi * j / n; rr = r * (1 + .03 * noise.noise(Vector((x * 1.4, math.cos(a), math.sin(a))) * 1.8)); v.append((x, rr * math.cos(a), rr * math.sin(a)))
    for i in range(m):
        for j in range(n): f.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    o = mesh('roll', v, f, cloth.m); o.location = (0, -.10, zc)
for s in (-1, 1):  # the rolled end
    pts = [(s * (1.60 + .02 * math.sin(t * .8)), (.03 + .0125 * t) * math.cos(t), (.03 + .0125 * t) * math.sin(t)) for t in [i * .12 for i in range(int(.335 / .0125 / .12))]]
    tube('spiral', pts, .042, cloth.m, 4).location = (0, -.10, zc)
for x in (-.78, .78):
    pts = [(x, .40 * math.cos(a), .40 * math.sin(a)) for a in [2 * math.pi * i / 60 for i in range(60)]]
    v, f = [], []
    for q in pts:
        for s in (-.11, .11): v.append((q[0] + s, q[1], q[2]))
    for i in range(60): a = i * 2; b = ((i + 1) % 60) * 2; f.append((a, a + 1, b + 1, b))
    o = mesh('tie', v, f, strap_m); o.location = (0, -.10, zc); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .05; m.offset = 0; bevel(o, .014)
# the question mark, riveted to the flap
q = text('mark', '?', 1.72, .045, .03, gold, 'C:/Windows/Fonts/georgiab.ttf'); C.view_layer.update()
p, n = solve(0, .34, .17); q.rotation_euler = (math.radians(86), 0, 0); q.location = (0, p.y - .06, CZ + .20)
# arrows and a candle
ash = wood('shaft', (.25, .13, .05), (.62, .40, .19), 2, 1.5)
def feather(col, name):
    m = M(name); w = m.noise(5, 4, .5, (1, 1, 14)); m.col(m.ramp(w, [(.3, tuple(c * .55 for c in col)), (.7, col)])).set(Roughness=.7, Sheen_Weight=.3); m.bump([(w, .5, .01)]); return m.m
red, white = feather((.62, .035, .02), 'red'), feather((.80, .74, .62), 'white')
def arrow(loc, rot, mat, nock):
    e = D.objects.new('arrow', None); C.collection.objects.link(e); e.location = loc; e.rotation_euler = rot
    parts = [tube('shaft', [(0, 0, -1.4), (0, 0, 1.3)], .036, ash, 6), tube('nock', [(0, 0, 1.28), (0, 0, 1.37)], .044, nock, 5), tube('wrap', [(0, 0, .48), (0, 0, .58)], .043, nock, 5), tube('wrap2', [(0, 0, 1.17), (0, 0, 1.22)], .043, nock, 5)]
    for i in range(3):
        a = 2 * math.pi * i / 3 + .5; v, f, n = [], [], 26
        for k in range(n + 1):
            t = k / n; h = .23 * min(1, (t / .55)) ** .8 * (1 if t < .86 else 1 - .45 * ((t - .86) / .14)); z = .55 + .62 * t + .05 * (h / .23)
            jag = .012 * random.random() * (1 if random.random() > .25 else 2.5)
            for s in (0, .5, 1): rad = .03 + (h - jag) * s; tw = a + .12 * s * t; v.append((rad * math.cos(tw), rad * math.sin(tw), z + .07 * s))
        for k in range(n):
            for j in range(2): q0 = k * 3 + j; f.append((q0, q0 + 1, q0 + 4, q0 + 3))
        o = mesh('vane', v, f, mat); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .012; parts.append(o)
    for o in parts: o.parent = e
T = CZ + H
arrow((-.92, .20, T - .02), (math.radians(4), math.radians(-17), .3), red, white)
arrow((-.50, .34, T + .16), (math.radians(-2), math.radians(-7), 1.0), white, red)
arrow((-.16, .16, T - .18), (math.radians(5), math.radians(5), 2.1), red, white)
wax = M('wax').set(Base_Color=(.88, .74, .50), Roughness=.42, Subsurface_Weight=.6, Subsurface_Scale=.12, Subsurface_Radius=(1., .55, .25)).m
can = lathe('candle', [(0, -.6), (.17, -.6), (.17, .60), (.168, .66), (.15, .695), (.11, .69), (.05, .655), (0, .65)], wax); can.location = (.62, .22, T - .02); can.rotation_euler = (0, math.radians(5), 0)
for a, ln in ((3.6, .30), (4.5, .44), (5.3, .22), (.4, .3)):
    d = tube('drip', [(.166 * math.cos(a), .166 * math.sin(a), .68), (.18 * math.cos(a), .18 * math.sin(a), .62), (.182 * math.cos(a + .05), .182 * math.sin(a + .05), .66 - ln)], .03, wax, 6, False, lambda t: .7 + .6 * t); d.parent = can
w = tube('wick', [(0, 0, .64), (.005, 0, .74), (.02, 0, .80)], .012, flat('wick', (.02, .015, .01), .9), 4); w.parent = can
fl = M('flame'); g = fl.n('ShaderNodeSeparateXYZ'); fl.l(fl.co, g.inputs[0]); mr = fl.n('ShaderNodeMapRange'); mr.inputs[1].default_value = 0; mr.inputs[2].default_value = .46; fl.l(g.outputs[2], mr.inputs[0])
fl.set(Base_Color=(0., 0., 0.), Emission_Strength=7.); fl.l(fl.ramp(mr.outputs[0], [(0., (.35, .12, .05)), (.25, (1., .50, .13)), (.6, (1., .62, .22)), (1., (1., .26, .03))]), fl.b.inputs['Emission Color'])
prof = [(.105 * math.sin(math.pi * min(1, t ** .62)) * (1 - t * .35), .46 * t) for t in [i / 40 for i in range(41)]]
fo = lathe('flame', prof, fl.m, 32); fo.location = (.03, 0, .74); fo.parent = can
L = light('POINT', (.68, .05, T + 1.05), (0, 0, 0), 55, (1., .55, .2), .12)
table(0.)
if MODE == 'feature':
    arrow((2.1, -1.35, .07), (math.radians(90), 0, math.radians(68)), red, white); arrow((2.35, -.75, .07), (math.radians(90), math.radians(40), math.radians(81)), white, red)
backdrop((.016, .050, .070), (.002, .005, .009)); bokeh([(1., .42, .10), (1., .55, .20), (.15, .50, .65)], 46, 5)
light('AREA', (-5.2, -4.2, 6.6), (0, 0, 1.6), 560, (1., .80, .58), 1.5); light('AREA', (5.2, 2.6, 4.4), (0, 0, 1.8), 760, (.30, .66, 1.), 1.3); light('AREA', (-4.6, 3.4, 3.8), (0, 0, 2), 380, (.38, .70, 1.), 1.2)
light('AREA', (1.5, -7, 1.0), (0, 0, 1.5), 28, (1., .86, .7), 3)
if MODE == 'logo':
    camera((-1.9, -9.2, 3.3), (0.0, 0, 2.10), 71, (-.1, -.9, 1.9), .9); render(HERE + '/out/pack_logo.png', 1024, 1024, env=.12, exposure=.15)
else:
    camera((-1.6, -12.2, 3.2), (1.95, 0, 2.0), 50, (-.1, -.9, 1.9), .9); render(HERE + '/out/pack_feature.png', 2560, 1440, env=.12, exposure=.1)
