# Compose the final walkthrough video: overlays (title, section banners, captions, room name, minimap) on
# WalkthroughOut/scene_raw.mp4 rendered by WalkthroughRenderer.cs, plus an outro with the golden-path maps.
# usage: python compose_walkthrough.py [out.mp4] [--height 1080] [--crf 21]
import json, subprocess, sys, os, math, argparse
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import imageio_ffmpeg

ap = argparse.ArgumentParser()
ap.add_argument('out', nargs='?', default=None)
ap.add_argument('--height', type=int, default=1080)
ap.add_argument('--crf', type=int, default=21)
ap.add_argument('--limit', type=int, default=0, help='only first N frames (testing)')
ap.add_argument('--start', type=int, default=0)
A = ap.parse_args()

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(PROJ, 'WalkthroughOut')
FF = imageio_ffmpeg.get_ffmpeg_exe()
route = json.load(open(os.path.join(PROJ, 'Tools', 'walkthrough_route.json'), encoding='utf-8'))
stops = route['stops']
FJ = json.load(open(os.path.join(OUT, 'frames.json'), encoding='utf-8'))
frames = FJ['frames']; fps = FJ['fps']; W, H = FJ['w'], FJ['h']
meta = json.load(open(os.path.join(OUT, 'map_meta.json')))
data = json.load(open(os.path.join(PROJ, 'Assets/RE9Whitebox/Data/care_center_whitebox.json'), encoding='utf-8'))
ROOMS = {r['floor'] + '|' + r['name']: r for r in data['rooms']}
path = json.load(open(os.path.join(OUT, 'path.json'), encoding='utf-8'))['frames']

FONT = 'C:/Windows/Fonts/msyh.ttc'; FONTB = 'C:/Windows/Fonts/msyhbd.ttc'
def F(sz, b=False): return ImageFont.truetype(FONTB if b else FONT, sz)
fTitle, fSub, fSec, fSecSub, fCap, fRoom, fRoomEn, fSmall = F(76, True), F(34), F(58, True), F(30), F(36), F(40, True), F(24), F(22)
ACC = (232, 160, 72)   # warm accent (west wing orange)

# ---------------- timeline: captions & banners ----------------
N = len(frames)
first_of_stop = {}
for i, f in enumerate(frames):
    if f['mode'] == 0 and f['stop'] not in first_of_stop: first_of_stop[f['stop']] = i
caps = []      # (start, end, text)
banners = []   # (start, end, title, sub)
for si, st in enumerate(stops):
    if si not in first_of_stop: continue
    i0 = first_of_stop[si]
    if st.get('section'): banners.append((i0, i0 + int(3.2 * fps), st['section'], st.get('sub', '')))
    if not st.get('caption'): continue
    start = i0
    if st.get('type', 'go') == 'go' and not st.get('cut'):
        # show when we enter the target room, or when the pause starts
        for j in range(i0, N):
            f = frames[j]
            if f['stop'] != si and j > i0 + 5: break
            if f['room'] == st['room'] or f['pause']: start = j; break
    caps.append([start, start + int(max(4.2, st.get('pause', 0) + 2.2) * fps), st['caption']])
caps.sort()
for k in range(len(caps) - 1): caps[k][1] = min(caps[k][1], caps[k + 1][0] - 2)
intro_n = sum(1 for f in frames if f['mode'] == 1)

# ---------------- minimap ----------------
scale = meta['h'] / (2 * meta['orthoSize'])
def mpx(x, z): return (meta['w'] / 2 + (x - meta['cx']) * scale, meta['h'] / 2 - (z - meta['cz']) * scale)
maps = {}
for fl in ('1F', '2F'):
    im = Image.open(os.path.join(OUT, f'map_{fl}.png')).convert('RGB')
    im = Image.blend(im, Image.new('RGB', im.size, (10, 10, 12)), 0.15)
    d = ImageDraw.Draw(im)
    prev = None
    for p in path:
        q = mpx(p['x'], p['z'])
        if prev and p['floor'] == fl and prev[1] == fl and math.dist(prev[0], q) < 3 * scale:
            d.line([prev[0], q], fill=(255, 205, 80), width=5)
        prev = (q, p['floor'])
    maps[fl] = im

MM_W, MM_H, MM_M = 400, 260, 46   # minimap size, metres across
def minimap(f):
    fl = f['floor'] if f['floor'] in maps else '1F'
    cx, cy = mpx(f['x'], f['z']); half_w = MM_M * scale / 2; half_h = half_w * MM_H / MM_W
    crop = maps[fl].crop((int(cx - half_w), int(cy - half_h), int(cx + half_w), int(cy + half_h))).resize((MM_W, MM_H), Image.BILINEAR)
    d = ImageDraw.Draw(crop)
    c = (MM_W / 2, MM_H / 2); a = math.radians(f['yaw'])
    fw = (math.sin(a), -math.cos(a)); rt = (-fw[1], fw[0])
    tip = (c[0] + fw[0] * 16, c[1] + fw[1] * 16)
    l = (c[0] - fw[0] * 9 + rt[0] * 9, c[1] - fw[1] * 9 + rt[1] * 9); r = (c[0] - fw[0] * 9 - rt[0] * 9, c[1] - fw[1] * 9 - rt[1] * 9)
    d.polygon([tip, l, (c[0] - fw[0] * 4, c[1] - fw[1] * 4), r], fill=(255, 70, 60), outline=(255, 255, 255))
    d.rectangle([0, 0, MM_W - 1, MM_H - 1], outline=(200, 200, 200), width=2)
    d.rectangle([0, 0, 52, 32], fill=(20, 20, 24)); d.text((8, 2), fl, font=F(24, True), fill=(255, 205, 80))
    return crop

# ---------------- drawing helpers ----------------
def alpha_for(i, s, e, fade=10):
    if i < s or i > e: return 0.0
    return min(1.0, (i - s) / fade, (e - i) / fade)

def text_box(base, xy, txt, font, a, pad=(22, 12), anchor='mm', fill=(255, 255, 255), bg=(12, 12, 14, 190)):
    if a <= 0: return
    ov = Image.new('RGBA', base.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
    bb = d.textbbox(xy, txt, font=font, anchor=anchor)
    d.rounded_rectangle([bb[0] - pad[0], bb[1] - pad[1], bb[2] + pad[0], bb[3] + pad[1]], radius=10, fill=bg[:3] + (int(bg[3] * a),))
    d.text(xy, txt, font=font, anchor=anchor, fill=fill + (int(255 * a),))
    base.alpha_composite(ov)

def overlay(i, f, img):
    base = img.convert('RGBA')
    if f['mode'] == 1:   # intro title
        a = alpha_for(i, 12, intro_n - 4, 20)
        ov = Image.new('RGBA', base.size, (0, 0, 0, int(110 * a))); base.alpha_composite(ov)
        d = ImageDraw.Draw(base)
        d.text((W / 2, H / 2 - 50), '罗德山疗养院 · 白盒流程演示', font=fTitle, anchor='mm', fill=(255, 255, 255, int(255 * a)))
        d.text((W / 2, H / 2 + 30), 'Resident Evil Requiem — Rhodes Hill Care Center Whitebox Walkthrough', font=fSub, anchor='mm', fill=(220, 220, 220, int(255 * a)))
        d.text((W / 2, H / 2 + 80), 'Unity 白盒复刻 · 黄金路径：大厅 → 西翼(月) → 东翼(日) → 第二阶段回收伏笔', font=fSmall, anchor='mm', fill=ACC + (int(255 * a),))
        return base
    # room name (top-left)
    r = ROOMS.get(f['room'])
    if r:
        d = ImageDraw.Draw(base)
        ov = Image.new('RGBA', base.size, (0, 0, 0, 0)); od = ImageDraw.Draw(ov)
        od.rectangle([40, 40, 46, 116], fill=ACC + (255,))
        od.text((62, 36), r['zh'].replace('(存档)', ''), font=fRoom, fill=(255, 255, 255, 255))
        od.text((64, 90), f"{f['floor']} · {r['name']}", font=fRoomEn, fill=(210, 210, 210, 255))
        sh = ov.filter(ImageFilter.GaussianBlur(3)); sh = Image.eval(sh, lambda v: v)  # soft shadow
        shadow = Image.new('RGBA', base.size, (0, 0, 0, 0)); shadow.putalpha(sh.getchannel('A').point(lambda v: int(v * 0.8)))
        base.alpha_composite(shadow); base.alpha_composite(ov)
    # minimap (top-right)
    mm = minimap(f).convert('RGBA'); base.alpha_composite(mm, (W - MM_W - 40, 40))
    # section banner
    for (s, e, t, sub) in banners:
        a = alpha_for(i, s, e, 12)
        if a > 0:
            ov = Image.new('RGBA', base.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
            d.rectangle([0, H / 2 - 95, W, H / 2 + 85], fill=(8, 8, 10, int(170 * a)))
            d.rectangle([W / 2 - 60, H / 2 - 70, W / 2 + 60, H / 2 - 64], fill=ACC + (int(255 * a),))
            d.text((W / 2, H / 2 - 8), t, font=fSec, anchor='mm', fill=(255, 255, 255, int(255 * a)))
            d.text((W / 2, H / 2 + 52), sub, font=fSecSub, anchor='mm', fill=(225, 225, 225, int(255 * a)))
            base.alpha_composite(ov)
    # caption (bottom)
    for (s, e, t) in caps:
        a = alpha_for(i, s, e, 8)
        if a > 0: text_box(base, (W / 2, H - 92), t, fCap, a)
    return base

def outro_frames():
    """golden path maps 1F/2F + closing line"""
    out = []
    for fl, label in (('1F', '一层 1F'), ('2F', '二层 2F')):
        m = maps[fl].resize((W, int(W * meta['h'] / meta['w'])), Image.BILINEAR)
        canvas = Image.new('RGB', (W, H), (14, 14, 16)); canvas.paste(m, (0, (H - m.height) // 2))
        base = canvas.convert('RGBA')
        text_box(base, (60, 60), f'黄金路径 · {label}', fRoom, 1.0, anchor='la')
        n = int(4.0 * fps)
        for k in range(n):
            a = min(1, k / 12, (n - k) / 12)
            fr = Image.blend(Image.new('RGB', (W, H)), base.convert('RGB'), a)
            out.append(fr)
    words = '流畅感 · 成就感 · 惊奇感 · 代入感'
    n = int(4.5 * fps)
    for k in range(n):
        a = min(1, k / 15, (n - k) / 15)
        im = Image.new('RGBA', (W, H), (10, 10, 12, 255)); d = ImageDraw.Draw(im)
        d.text((W / 2, H / 2 - 40), words, font=fSec, anchor='mm', fill=(255, 255, 255, int(255 * a)))
        d.text((W / 2, H / 2 + 40), '“好关卡的本质不是设计多复杂，而是把它藏得够深。” — 参考：B站 龙孑酱《白盒拆解》', font=fSmall, anchor='mm', fill=(200, 200, 200, int(255 * a)))
        d.text((W / 2, H - 60), 'Level whitebox & walkthrough: Jim · Unity (scripted camera, offscreen render)', font=fSmall, anchor='mm', fill=(150, 150, 150, int(255 * a)))
        out.append(im.convert('RGB'))
    return out

# ---------------- pipe ----------------
src = os.path.join(OUT, 'scene_raw.mp4')
dst = A.out or os.path.join(OUT, 'RE9_CareCenter_Walkthrough.mp4')
oh = A.height; ow = int(round(W * oh / H / 2)) * 2
dec = subprocess.Popen([FF, '-loglevel', 'error', '-i', src, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], stdout=subprocess.PIPE)
enc = subprocess.Popen([FF, '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(fps), '-i', '-',
                        '-vf', f'scale={ow}:{oh}:flags=lanczos', '-c:v', 'libx264', '-preset', 'slow', '-crf', str(A.crf),
                        '-pix_fmt', 'yuv420p', '-movflags', '+faststart', dst], stdin=subprocess.PIPE)
fsz = W * H * 3
for i, f in enumerate(frames):
    buf = dec.stdout.read(fsz)
    if len(buf) < fsz: print('decoder ended early at', i); break
    if i < A.start: continue
    if A.limit and i >= A.start + A.limit: break
    arr = np.frombuffer(buf, np.uint8).reshape(H, W, 3)
    if f.get('fade', 0) > 0: arr = (arr * (1 - f['fade'])).astype(np.uint8)
    img = overlay(i, f, Image.fromarray(arr)).convert('RGB')
    enc.stdin.write(img.tobytes())
    if i % 600 == 0: print('frame', i, '/', N, flush=True)
if not A.limit:
    for im in outro_frames(): enc.stdin.write(im.tobytes())
dec.stdout.close(); dec.kill()
enc.stdin.close(); enc.wait()
print('wrote', dst, os.path.getsize(dst) // 1024, 'KB')
