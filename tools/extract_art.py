# Pulls every image and model out of the Electron build's art files into the Godot project's art/ folder.
import json, base64, os, io, struct, sys
import numpy as np
from PIL import Image
A = "/home/claude/game/x/Creator's Lemonade-win32-x64/resources/app/"
OUT = "/home/claude/godot/art/"

def load(f, var):
    s = open(A + f, encoding='utf-8').read()
    i = s.index('window.' + var + '=') + len('window.' + var + '=')
    return json.JSONDecoder().raw_decode(s[i:])[0]

def img(data_url):
    b = base64.b64decode(data_url.split(',', 1)[1])
    return Image.open(io.BytesIO(b))

def save(im, path, mode=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if mode: im = im.convert(mode)
    path = path[:-4] + '.webp'
    q = 95 if ('_n.' in path or path.endswith('_n.png')) else 90
    if path.startswith(OUT + 'icons') or path.startswith(OUT + 'ui'): im.save(path, lossless=True)
    else: im.save(path, quality=q, method=4)

n = 0
# ---- Blender-baked surfaces: colour (with the baked light mixed in, as the JS does), normal, shine, glow
BL = load('blender.js', 'FDBL')
for k, T in BL['tex'].items():
    c = img(T['c']).convert('RGBA'); l = img(T['l']).convert('L').resize(c.size)
    a = np.asarray(c).astype(np.float32); L = np.asarray(l).astype(np.float32)
    f = 1.0 + 0.3 * (L / 200.0 - 1.0)
    a[..., :3] = np.clip(a[..., :3] * f[..., None], 0, 255)
    if not T.get('cut'): a[..., 3] = 255
    save(Image.fromarray(a.astype(np.uint8), 'RGBA'), OUT + f'surfaces/{k}_c.png'); n += 1
    save(img(T['n']), OUT + f'surfaces/{k}_n.png', 'RGB'); n += 1
    # shine map -> roughness (bright shine = smooth)
    s = np.asarray(img(T['s']).convert('L').resize(c.size)).astype(np.float32) / 255.0
    rough = np.clip(1.0 - s * 0.8, 0.15, 1.0)
    save(Image.fromarray((rough * 255).astype(np.uint8), 'L'), OUT + f'surfaces/{k}_r.png'); n += 1
    if 'g' in T: save(img(T['g']), OUT + f'surfaces/{k}_g.png', 'RGBA'); n += 1
# the Blender statues and the giant hand (for Orrin's Silence, later): raw arrays
for k, M in BL['mesh'].items():
    q = np.frombuffer(base64.b64decode(M['p']), np.uint16).reshape(-1, 3).astype(np.float32)
    lo = np.array(M['lo'], np.float32); hi = np.array(M['hi'], np.float32)
    P = lo + q / 65535.0 * (hi - lo)
    N = np.frombuffer(base64.b64decode(M['n']), np.int8).reshape(-1, 3).astype(np.float32) / 127.0
    C = np.frombuffer(base64.b64decode(M['c']), np.uint8).astype(np.float32) / 255.0
    I = np.frombuffer(base64.b64decode(M['i']), np.uint16).astype(np.uint32)
    os.makedirs(OUT + 'models', exist_ok=True)
    with open(OUT + f'models/{k}.bin', 'wb') as f:
        f.write(struct.pack('<II', len(P), len(I)))
        f.write(P.astype('<f4').tobytes()); f.write(N.astype('<f4').tobytes()); f.write(C.astype('<f4').tobytes()); f.write(I.astype('<u4').tobytes())
    n += 1

# ---- weapon models: one atlas (3×2 material cells) and a mesh per kind with a material role per vertex
HW = load('hand.js', 'FDHW')
save(img(HW['c']), OUT + 'weapons/atlas_c.png', 'RGBA'); save(img(HW['n']), OUT + 'weapons/atlas_n.png', 'RGB'); n += 2
for k, D in HW['k'].items():
    p = np.frombuffer(base64.b64decode(D['p']), np.int16).reshape(-1, 3).astype(np.float64)
    P = (p + 32500) * D['s'] + np.array(D['lo'])
    N = np.frombuffer(base64.b64decode(D['n']), np.int8).reshape(-1, 3).astype(np.float32) / 127.0
    R = np.frombuffer(base64.b64decode(D['r']), np.uint8)
    I = np.frombuffer(base64.b64decode(D['i']), np.uint32 if D['big'] else np.uint16).astype(np.uint32)
    with open(OUT + f'weapons/{k}.bin', 'wb') as f:
        f.write(struct.pack('<II', len(P), len(I)))
        f.write(P.astype('<f4').tobytes()); f.write(N.astype('<f4').tobytes()); f.write(R.astype(np.uint8).tobytes()); f.write(I.astype('<u4').tobytes())
    n += 1

# ---- people and creature materials
CS = load('chars.js', 'FDCS')
for k, d in CS['t'].items(): save(img(d), OUT + f'chars/{k}.png', 'RGBA'); n += 1
for k, T in CS['h'].items():
    for ch in ('c', 'n', 'l'): save(img(T[ch]), OUT + f'chars/hide_{k}_{ch}.png', 'RGBA' if ch == 'c' else 'RGB'); n += 1
# ---- nature, sky, fx, deco, menus
NT = load('nature.js', 'FDNT')
for k in ('bark', 'cactus', 'crystal'):
    for ch in ('c', 'n', 'l'): save(img(NT[k][ch]), OUT + f'nature/{k}_{ch}.png', 'RGBA' if ch == 'c' else 'RGB'); n += 1
for i, d in enumerate(NT['water']): save(img(d), OUT + f'nature/water_{i}.png', 'RGBA'); n += 1
SK = load('sky.js', 'FDSK')
for i, d in enumerate(SK['cloud']): save(img(d), OUT + f'sky/cloud_{i}.png', 'RGBA'); n += 1
save(img(SK['moon']), OUT + 'sky/moon.png', 'RGBA'); n += 1
FX = load('fx.js', 'FDFXT')
save(img(FX['flame']), OUT + 'fx/flame.png', 'RGBA'); n += 1
for i, d in enumerate(FX['smoke']): save(img(d), OUT + f'fx/smoke_{i}.png', 'RGBA'); n += 1
DC = load('deco.js', 'FDDC')
for k, d in DC.items(): save(img(d), OUT + f'deco/{k}.png', 'RGBA'); n += 1
UI = load('ui.js', 'FDUI')
for k, d in UI.items(): save(img(d), OUT + f'ui/{k}.png', 'RGBA'); n += 1
# ---- item icons: one per weapon (by number), materials and gear
IC = load('icons.js', 'FDIC')
for i, d in enumerate(IC['w']): save(img(d), OUT + f'icons/w{i + 1}.png', 'RGBA'); n += 1
for k, d in IC['m'].items(): save(img(d), OUT + f'icons/m_{k}.png', 'RGBA'); n += 1
for k, d in IC['a'].items():
    save(img(d[0]), OUT + f'icons/a_{k}_s.png', 'RGBA'); save(img(d[1]), OUT + f'icons/a_{k}_m.png', 'RGBA'); n += 2   # grey render, mask (R main, G trim, B gem)
print('files', n)

# ---- a grey grass detail for the wild's ground (the lawn's light and dark only), so each land keeps its own colours
lw = np.asarray(Image.open(OUT + 'surfaces/lawn_c.webp').convert('RGB')).astype(np.float32)
L = (lw[..., 0] * 0.3 + lw[..., 1] * 0.59 + lw[..., 2] * 0.11) / 255.0
g = (np.clip((L - L.mean()) / (L.std() + 1e-6) * 0.11 + 0.86, 0, 1) * 255).astype(np.uint8)
save(Image.fromarray(np.dstack([g, g, g]), 'RGB'), OUT + 'surfaces/lawnd_c.png')
for ch in ('n', 'r'):
    Image.open(OUT + f'surfaces/lawn_{ch}.webp').save(OUT + f'surfaces/lawnd_{ch}.webp', quality=95 if ch == 'n' else 90)
print('lawn detail')
