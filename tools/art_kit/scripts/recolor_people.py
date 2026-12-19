"""Dark-fantasy palette for people: clothing and gear colours in the outfit, monster and hero tables and the
random villager CLOTH/LEGS pools go darker, greyer and grimier. Skin, eyes, lips, hair and glows are kept;
three pale/ashen/cursed skin tones join the villager skin pool. Reads the original page, writes a copy."""
import re, sys, colorsys, json
SRC, DST = sys.argv[1], sys.argv[2]
t = open(SRC, encoding="utf-8").read()
KEEP_KEYS = ("skin", "iris", "lips", "nose", "hair", "brow", "horn", "glow")
GRIME = (0.24, 0.2, 0.16)
log = []

def dark(hexs):
    h = hexs.lstrip("#")
    if len(h) == 3: h = "".join(c * 2 for c in h)
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    H, S, V = colorsys.rgb_to_hsv(r, g, b)
    if S < 0.12:   S2, V2 = S * 0.8, V * 0.86            # steel, linen, greys: a little dimmer
    else:          S2, V2 = S * 0.58, V * 0.76           # dyes: faded and dirtier
    r, g, b = colorsys.hsv_to_rgb(H, S2, V2)
    r, g, b = (c * 0.88 + gk * 0.12 for c, gk in zip((r, g, b), GRIME))
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(c * 255))) for c in (r, g, b))

def block(start_marker):
    i = t.find(start_marker); assert i >= 0 and t.count(start_marker) == 1, start_marker
    j = t.find("{", i); depth = 0; k = j
    while True:
        c = t[k]
        if c == "{": depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0: return i, k + 1
        k += 1

def recolor(seg, skip_args_re=None):
    skip_spans = []
    if skip_args_re:
        for m in re.finditer(skip_args_re, seg):
            gs = [g for g in range(1, (m.lastindex or 0) + 1) if m.group(g) is not None]
            if gs:
                for g in gs: skip_spans.append((m.start(g), m.end(g)))
            else: skip_spans.append((m.start(), m.end()))
    def rep(m):
        a = m.start()
        if any(s <= a < e for s, e in skip_spans): return m.group(0)
        before = seg[max(0, a - 10):a]
        if any(re.search(r"\b" + k + r"\s*:\s*'?@?$", before) for k in KEEP_KEYS): return m.group(0)
        new = dark(m.group(0)); log.append((m.group(0), new)); return new
    return re.sub(r"#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b(?![0-9a-fA-F])", rep, seg)

pieces = []
KRE = r"K\(('#[0-9a-fA-F]{3,6}'), '[^']*', '\w+', (?:null|'@?#[0-9a-fA-F]{3,6}'), ('#[0-9a-fA-F]{3,6}')?"
for marker, skip in (("const outfits = {", KRE),            # K(skin, top, kind, legs, hair): keep skin and hair
                     ("const monsters = {", None),
                     ("const heroes = {", r"hero\('#[0-9a-fA-F]{3,6}', '#[0-9a-fA-F]{3,6}'")):   # skin, hair
    a, b = block(marker); pieces.append((a, b, recolor(t[a:b], skip)))
for a, b, new in sorted(pieces, reverse=True): t = t[:a] + new + t[b:]

# villager pools
m = re.search(r"CLOTH = \[([^\]]*)\], LEGS = \[([^\]]*)\]", t); assert m
cl = re.sub(r"#[0-9a-fA-F]{6}", lambda x: dark(x.group(0)), m.group(1)); lg = re.sub(r"#[0-9a-fA-F]{6}", lambda x: dark(x.group(0)), m.group(2))
t = t[:m.start()] + f"CLOTH = [{cl}], LEGS = [{lg}]" + t[m.end():]
old_sk = "const SKINS = ['#f0c8a8', '#e8b890', '#d8a078', '#c8906a', '#b07a54', '#9a6444', '#7a4a30', '#5a3422']"
assert t.count(old_sk) == 1
t = t.replace(old_sk, old_sk[:-1] + ", '#d2cbbf', '#b8b6ab', '#9ea19a']")      # pallid, ashen, grey-cursed
# stars: a hot core, a soft halo and a four-point glint on the bright ones (sprites drawn a little larger)
OLD_FS = "float a=smoothstep(1.,.15,r);gl_FragColor=vec4(vC*a*uA*smoothstep(-.01,.08,vY),1.);"
NEW_FS = ("float a=exp(-r*r*14.)*1.15+exp(-r*3.2)*.28;"
          "float sp=(max(0.,1.-abs(p.x)*26.)*max(0.,1.-abs(p.y)*2.2)+max(0.,1.-abs(p.y)*26.)*max(0.,1.-abs(p.x)*2.2))*smoothstep(2.2,4.2,vS);"
          "a=(a+sp*.55)*smoothstep(1.,.7,r);gl_FragColor=vec4(vC*a*uA*smoothstep(-.01,.08,vY),1.);")
assert t.count(OLD_FS) == 1; t = t.replace(OLD_FS, NEW_FS)
assert t.count("gl_PointSize=sz*uPR;") == 1; t = t.replace("gl_PointSize=sz*uPR;", "vS=sz;gl_PointSize=sz*uPR*2.1;")
OLD_VD = "uniform float uT,uPR;varying vec3 vC;varying float vY;"
assert t.count(OLD_VD) == 1; t = t.replace(OLD_VD, "uniform float uT,uPR;varying vec3 vC;varying float vY;varying float vS;")
OLD_FD = "fragmentShader:'uniform float uA;varying vec3 vC;varying float vY;void main(){vec2 p=gl_PointCoord-.5;"
assert t.count(OLD_FD) == 1; t = t.replace(OLD_FD, "fragmentShader:'uniform float uA;varying vec3 vC;varying float vY;varying float vS;void main(){vec2 p=gl_PointCoord-.5;")
open(DST, "w", encoding="utf-8").write(t)
print(len(log), "colours changed; samples:", log[:8])
