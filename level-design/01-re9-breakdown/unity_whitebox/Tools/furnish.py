# Room interiors for the whitebox: furniture blockouts, guide lights and enemy/NPC placeholders.
#   python furnish.py <flat.json in> <flat.json out>
# Adds "props", "lights", "actors" arrays (read by CareCenterWhiteboxGenerator.cs).
#  - Recipes fill rooms by type along the walls, keeping doors and a central walkway clear.
#  - interiors.json adds hand-placed set pieces (key furniture, guide lights, enemies) at normalised
#    room-bbox coords [u,v] (u: west->east, v: south->north) and an optional absolute "xz".
# Everything is a placeholder blockout designed from the reference notes (B站 拆解 + walkthrough), not game data.
import json, sys, math, random, os
from shapely.geometry import Polygon, Point, box
from shapely import affinity
from shapely.ops import unary_union

src, dst = sys.argv[1], sys.argv[2]
D = json.load(open(src, encoding='utf-8'))
HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = json.load(open(os.path.join(HERE, 'interiors.json'), encoding='utf-8'))
rnd = random.Random(9)

rooms = {}
for r in D['rooms']:
    o = r['outline']; pts = [(o[i], o[i + 1]) for i in range(0, len(o), 2)]
    p = Polygon(pts).buffer(0)
    if p.geom_type != 'Polygon': p = max(p.geoms, key=lambda g: g.area)
    rooms[r['floor'] + '|' + r['name']] = dict(r, poly=p)

door_zones = {}
for d in D['doors']:
    c = Point(d['center']); z = c.buffer(d['width'] / 2 + 1.0)
    for rn in d['rooms']: door_zones.setdefault(d['floor'] + '|' + rn, []).append(z)
for s in D['stairs']:   # keep stair feet / heads and flights clear
    from shapely.geometry import LineString
    fp = LineString([s['start'], s['end']]).buffer(s['width'] / 2 + 0.9, cap_style=2)
    for k, r in rooms.items():
        if r['floor'] in (s['from'], s['to']) and r['poly'].intersects(fp): door_zones.setdefault(k, []).append(fp)

props, lights, actors = [], [], []
placed = {}   # room -> list of footprints

def fp_of(x, z, w, d, yaw):
    b = box(-w / 2, -d / 2, w / 2, d / 2); b = affinity.rotate(b, -yaw, origin=(0, 0)); return affinity.translate(b, x, z)

def ok(key, f, margin=0.10, check_doors=True):
    r = rooms[key]
    if not r['poly'].buffer(-margin).contains(f): return False
    if check_doors and any(f.intersects(z) for z in door_zones.get(key, [])): return False
    if any(f.intersects(o) for o in placed.get(key, [])): return False
    return True

def add(key, typ, x, z, w, d, h, yaw=0, y=0.0, mat=None, collide=True, force=False, check_doors=True):
    f = fp_of(x, z, w, d, yaw)
    if not force and not ok(key, f, check_doors=check_doors): return False
    placed.setdefault(key, []).append(f.buffer(0.05))
    props.append({'floor': rooms[key]['floor'], 'room': rooms[key]['name'], 'type': typ, 'pos': [round(x, 3), round(z, 3)],
                  'size': [round(w, 3), round(d, 3), round(h, 3)], 'yaw': round(yaw, 1), 'y': round(y, 3), 'mat': mat or typ, 'collide': collide})
    return True

def along_walls(key, typ, w, d, h, spacing=0.15, fill=0.6, mat=None, min_edge=1.2, gap_every=0):
    """line the room's walls with items (backs to the wall)"""
    r = rooms[key]; p = r['poly'].exterior
    cs = list(p.coords); ccw = r['poly'].exterior.is_ccw
    n_ok = 0
    for i in range(len(cs) - 1):
        (ax, az), (bx, bz) = cs[i], cs[i + 1]
        L = math.hypot(bx - ax, bz - az)
        if L < min_edge: continue
        ux, uz = (bx - ax) / L, (bz - az) / L
        nx, nz = (-uz, ux) if ccw else (uz, -ux)   # inward normal
        t = 0.3 + w / 2; k = 0
        while t < L - 0.3 - w / 2:
            if rnd.random() < fill and not (gap_every and k % gap_every == gap_every - 1):
                x = ax + ux * t + nx * (d / 2 + 0.12); z = az + uz * t + nz * (d / 2 + 0.12)
                if add(key, typ, x, z, w, d, h, yaw=math.degrees(math.atan2(-uz, ux)), mat=mat): n_ok += 1
            t += w + spacing; k += 1
    return n_ok

def centre(key):
    c = rooms[key]['poly'].centroid; return c.x, c.y

def uv(key, u, v):
    x0, z0, x1, z1 = rooms[key]['poly'].bounds; return x0 + (x1 - x0) * u, z0 + (z1 - z0) * v

DOORS = {}
for d in D['doors']:
    DOORS[d['key']] = d; f, a, b = d['key'].split('|'); DOORS[f'{f}|{b}|{a}'] = d
def door_pt(dkey, roomkey, along, inward):
    d = DOORS[dkey]; c = d['center']; u = d['dir']; n = (-u[1], u[0])
    p = Point(c[0] + n[0] * 0.5, c[1] + n[1] * 0.5)
    if not rooms[roomkey]['poly'].contains(p): n = (-n[0], -n[1])
    return c[0] + u[0] * along + n[0] * inward, c[1] + u[1] * along + n[1] * inward

# ---------------- recipes ----------------
def R_ward(k):
    along_walls(k, 'bed', 0.95, 2.05, 0.65, spacing=1.2, fill=0.9, min_edge=2.4)
    along_walls(k, 'cabinet', 0.5, 0.45, 0.8, fill=0.5)
def R_office(k):
    x, z = centre(k); add(k, 'desk', x, z, 1.6, 0.8, 0.76) or add(k, 'desk', *uv(k, 0.5, 0.35), 1.6, 0.8, 0.76)
    along_walls(k, 'shelf', 1.0, 0.4, 2.0, fill=0.45)
    along_walls(k, 'cabinet', 0.5, 0.6, 1.3, fill=0.4)
def R_archive(k):
    along_walls(k, 'shelf', 1.2, 0.45, 2.1, spacing=0.05, fill=0.85)
    x0, z0, x1, z1 = rooms[k]['poly'].bounds
    horiz = (x1 - x0) >= (z1 - z0)
    for i in range(1, 6):
        if horiz:
            x = x0 + (x1 - x0) * i / 6; add(k, 'shelf', x, (z0 + z1) / 2, 0.45, min(3.0, (z1 - z0) - 3.2), 2.1)
        else:
            z = z0 + (z1 - z0) * i / 6; add(k, 'shelf', (x0 + x1) / 2, z, min(3.0, (x1 - x0) - 3.2), 0.45, 2.1)
def R_kitchen(k):
    along_walls(k, 'counter', 1.2, 0.7, 0.92, spacing=0.0, fill=0.85, mat='steel')
    x, z = centre(k); add(k, 'counter', x, z, 3.2, 1.1, 0.92, mat='steel')
def R_storage(k):
    along_walls(k, 'shelf', 1.2, 0.5, 2.0, spacing=0.05, fill=0.85)
def R_cold(k):
    along_walls(k, 'fridge', 1.2, 0.8, 2.2, spacing=0.05, fill=0.9, mat='steel')
def R_dining(k):
    x0, z0, x1, z1 = rooms[k]['poly'].bounds
    for v in (0.22, 0.5, 0.78):
        x, z = uv(k, 0.5, v); add(k, 'table', x, z, 1.1, 3.4, 0.76, mat='wood')
        for s in (-1, 1):
            for dz in (-1.1, 0, 1.1): add(k, 'chair', x + s * 0.85, z + dz, 0.45, 0.45, 0.9, mat='wood')
def R_lab(k):
    along_walls(k, 'bench', 1.6, 0.75, 0.92, spacing=0.2, fill=0.7, mat='steel')
    x, z = centre(k); add(k, 'bench', x, z, 2.6, 1.0, 0.92, mat='steel')
def R_conf(k):
    x, z = centre(k); x0, z0, x1, z1 = rooms[k]['poly'].bounds
    horiz = (x1 - x0) >= (z1 - z0)
    w, d = (4.2, 1.4) if horiz else (1.4, 4.2)
    add(k, 'table', x, z, w, d, 0.76, mat='wood')
    along_walls(k, 'cabinet', 1.0, 0.45, 1.0, fill=0.3)
def R_locker(k):
    along_walls(k, 'locker', 0.55, 0.5, 1.95, spacing=0.0, fill=1.0, mat='steel')
def R_restroom(k):
    along_walls(k, 'stall', 1.0, 1.4, 2.0, spacing=0.0, fill=0.7)
def R_lounge(k):
    along_walls(k, 'sofa', 2.0, 0.85, 0.8, spacing=1.0, fill=0.6, mat='fabric')
    x, z = centre(k); add(k, 'table', x, z, 1.2, 0.7, 0.45, mat='wood')
def R_exam(k):
    x, z = centre(k); add(k, 'bed', x, z, 0.8, 2.0, 0.85, mat='steel')
    along_walls(k, 'cabinet', 0.8, 0.5, 1.8, fill=0.5, mat='steel')
def R_corr(k):
    along_walls(k, 'cabinet', 0.9, 0.4, 1.0, spacing=4.0, fill=0.35)

RECIPES = [
    (('Room 20', 'Isolation Room', 'Rehabilitation Ward', 'Rehabilitation Overflow', 'Isolation Ward'), R_ward),
    (('Filing Room', 'Records Room', 'Archive Room', 'Filing Storeroom'), R_archive),
    (('Kitchen',), R_kitchen),
    (('Kitchenette',), R_storage),
    (('Pantry', 'Closet', 'Storeroom', 'Medical Supply', 'Medication Room'), R_storage),
    (('Cold Storage',), R_cold),
    (('Dining Room',), R_dining),
    (('Blood Lab', 'Research Lab', 'Blood Reports', 'Prep Room'), R_lab),
    (('Conference Room',), R_conf),
    (('Locker Room',), R_locker),
    (('Restroom',), R_restroom),
    (('Lounge', 'Waiting Room'), R_lounge),
    (('Examination Room', 'Treatment Room', 'Observation Room'), R_exam),
    (('Office', 'Guard Office', "Nurses' Station"), R_office),
    (('Corridor', 'Hallway', 'Lobby', 'Entry', 'Passage'), R_corr),
]
SKIP_AUTO = set(SPEC.get('skip_auto', []))

# hand-placed set pieces first (they win their spot), then recipes
for item in SPEC['items']:
    k = item['room']
    if k not in rooms: print('WARN unknown room', k); continue
    if 'xz' in item: x, z = item['xz']
    elif 'door' in item:
        x, z = door_pt(item['door'], k, *item.get('off', [0, 0.8]))
    else: x, z = uv(k, *item['at'])
    kind = item.get('kind', 'prop')
    if kind == 'prop':
        s = item.get('size', [1, 1, 1])
        okp = add(k, item['type'], x, z, s[0], s[1], s[2], yaw=item.get('yaw', 0), y=item.get('y', 0), mat=item.get('mat'),
                  collide=item.get('collide', True), force=item.get('force', False), check_doors=not item.get('nodoorcheck', False))
        if not okp: print('WARN prop rejected', k, item['type'], [round(x, 1), round(z, 1)])
    elif kind == 'light':
        lights.append({'floor': rooms[k]['floor'], 'room': rooms[k]['name'], 'type': item.get('type', 'lamp'), 'pos': [round(x, 3), round(item.get('y', 2.0), 3), round(z, 3)],
                       'color': item.get('color', [1, 0.8, 0.55]), 'intensity': item.get('intensity', 1.6), 'range': item.get('range', 6),
                       'group': item.get('group', ''), 'label': item.get('label', '')})
    elif kind == 'actor':
        a = {'floor': rooms[k]['floor'], 'room': rooms[k]['name'], 'type': item['type'], 'label': item.get('label', ''),
             'pos': [round(x, 3), round(z, 3)], 'yaw': item.get('yaw', 0), 'pose': item.get('pose', 'stand'), 'y': item.get('y', 0.0), 'speed': item.get('speed', 0.0), 'patrol': []}
        for q in item.get('patrol', []):
            px, pz = q if item.get('patrol_abs') else uv(k, *q); a['patrol'] += [round(px, 3), round(pz, 3)]
        actors.append(a)
        if a['pose'] != 'lying' and not a['patrol']:
            placed.setdefault(k, []).append(Point(x, z).buffer(0.55 * item.get('scale', 1)))
        a['scale'] = item.get('scale', 1.0)

for k, r in rooms.items():
    if r['floor'] not in ('1F', '2F') or k in SKIP_AUTO or r['cat'] in ('hub', 'stairs', 'outdoor', 'save'): continue
    for keys, fn in RECIPES:
        if any(s in r['name'] for s in keys): fn(k); break

print(f'props {len(props)}, lights {len(lights)}, actors {len(actors)}')
D['props'], D['lights'], D['actors'] = props, lights, actors
json.dump(D, open(dst, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))

# sanity: actors (not validated like props) must not stand in a doorway
import math as _m
for _a in D.get('actors', []):
    for _d in D['doors']:
        if _d['floor'] == _a['floor'] and _m.dist(_d['center'], _a['pos']) < 1.1:
            print('WARN actor near door', _a['room'], _a['type'], _a['pos'], '|'.join(_d['rooms']))
