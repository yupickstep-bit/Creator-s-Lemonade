"""Rebuild the game's texture data files with the new images, add the new nature models and crystal glow map,
and patch giants.js for 4 quality tiers, the new models and the crystal glow. Writes into /home/claude/build/."""
import json, re, os, base64, sys
APP = "/home/claude/game_raw/Creator's Lemonade-win32-x64/resources/app"
NEW = "/home/claude/tex_new"; OUT = "/home/claude/build"
os.makedirs(OUT, exist_ok=True)
idx = json.load(open("/home/claude/tex_orig/index.json"))
b64 = lambda p: "data:image/webp;base64," + base64.b64encode(open(p, "rb").read()).decode()
report = {}

def set_in(obj, path, val):
    for k in path[:-1]: obj = obj[int(k)] if isinstance(obj, list) else obj[k]
    last = path[-1]
    if isinstance(obj, list): obj[int(last)] = val
    else: obj[last] = val

for f in ["blender.js", "chars.js", "nature.js", "deco.js", "sky.js", "fx.js", "hand.js"]:
    txt = open(f"{APP}/{f}", encoding="utf-8").read()
    m = re.search(r"window\.\w+\s*=\s*\{", txt); start = m.end() - 1
    obj, end = json.JSONDecoder().raw_decode(txt[start:])
    prefix, suffix = txt[:start], txt[start + end:]
    n_new = n_kept = 0
    for e in idx:
        if e["file"] != f: continue
        p = os.path.join(NEW, e["out"])
        if os.path.exists(p): set_in(obj, e["key"], b64(p)); n_new += 1
        else: n_kept += 1
    if f == "sky.js":
        obj["sun"] = b64(f"{NEW}/sky/sun.webp")
    if f == "nature.js":
        obj["crystal"]["g"] = b64(f"{NEW}/nature/crystal/g.webp")
        obj["leafcard"] = {"c": b64(f"{NEW}/nature/leafcard/c.webp")}
        obj["mesh"] = json.load(open("/home/claude/nature_meshes.json"))
    data = json.dumps(obj, separators=(",", ":"))
    open(f"{OUT}/{f}", "w", encoding="utf-8").write(prefix + data + suffix)
    report[f] = (n_new, n_kept, round(os.path.getsize(f"{APP}/{f}") / 1e6, 2), round(os.path.getsize(f"{OUT}/{f}") / 1e6, 2))

# ---------------- giants.js ----------------
g = open(f"{APP}/giants.js", encoding="utf-8").read()
def rep(old, new):
    global g
    assert g.count(old) == 1, ("not unique", old[:80]); g = g.replace(old, new)

# 1) four tiers for the world surfaces: High now 1024
rep("size:{potato:128,light:256,full:512,high:512}", "size:{potato:128,light:256,full:512,high:1024}")

# 2) a tier-sized copy of an image (people, creatures and nature loaded the full image on every setting)
HELPER = r"""
// RETEXTURE (dark-fantasy pass): every surface ships at 1024 and is sized per quality setting:
// High 1024, Full 512, Light 256, Potato 128 (character tiles: High 512, Full 256; they are not used below Full).
function fdTierCv(im,S){const q=(typeof SET!=='undefined'&&SET.quality)||'high';S=S||{potato:128,light:256,full:512,high:1024};const W=im.naturalWidth||im.width,H=im.naturalHeight||im.height,s=Math.min(S[q]||512,W);
  if(!W||s>=W)return im;const c=document.createElement('canvas');c.width=s;c.height=Math.max(1,Math.round(s*H/W));const x=c.getContext('2d');x.imageSmoothingQuality='high';x.drawImage(im,0,0,c.width,c.height);return c}
"""
i = g.find("// RETEXTURE BATCHES 4 AND 5"); assert i > 0; g = g[:i] + HELPER + g[i:]
rep("ks.forEach(k=>{const im=new Image();im.onload=()=>{const t=new THREE.Texture(im);",
    "ks.forEach(k=>{const im=new Image();im.onload=()=>{const t=new THREE.Texture(fdTierCv(im,{potato:128,light:128,full:256,high:512}));")
rep("const tx=u=>{const im=new Image(),t=new THREE.Texture(im);im.onload=()=>{t.needsUpdate=true};",
    "const tx=u=>{const im=new Image(),t=new THREE.Texture(im);im.onload=()=>{t.image=fdTierCv(im);t.needsUpdate=true};")
rep("function ntTex(u,lin){const im=new Image(),t=new THREE.Texture(im);im.onload=()=>{t.needsUpdate=true};",
    "function ntTex(u,lin){const im=new Image(),t=new THREE.Texture(im);im.onload=()=>{t.image=fdTierCv(im);t.needsUpdate=true};")

# 3) crystals glow from inside (their own colour, a slow pulse), then the new models go in
rep("const cr=W.trees.crystal[0];cr.map=ntTex(D.crystal.l);cr.color.setScalar(1.35);cr.needsUpdate=true}catch(e){console.warn('nature',e)}}",
    "const cr=W.trees.crystal[0];cr.map=ntTex(D.crystal.l);cr.color.setScalar(1.35);"
    "if(D.crystal.g){const gt=ntTex(D.crystal.g),ok=cr.customProgramCacheKey;cr.emissive.setHex(0x0a0f14);"
    "cr.onBeforeCompile=function(sh,r){THREE.Material.prototype.onBeforeCompile.call(this,sh,r);sh.uniforms.fdGlow={value:gt};sh.uniforms.fdGT=(typeof FDTIME!=='undefined'&&FDTIME)||{value:0};"
    "sh.fragmentShader='uniform sampler2D fdGlow;uniform float fdGT;\\n'+sh.fragmentShader.replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\\n#if defined(USE_COLOR)&&defined(USE_MAP)\\n{vec3 gc=vColor*vColor*1.6;float gv=texture2D(fdGlow,vUv).r;float pl=0.8+0.2*sin(fdGT*1.6+vUv.y*3.0);totalEmissiveRadiance+=gc*gv*pl*0.9;}\\n#endif')};"
    "cr.customProgramCacheKey=function(){return (ok?ok.call(this):'')+'|fdglow'}}"
    "cr.needsUpdate=true;ntModels(W)}catch(e){console.warn('nature',e)}}")

MODELS = r"""
// RETEXTURE (dark-fantasy pass): Blender-modelled trees (round, tapered trunks with root flare and branches),
// a ribbed saguaro and a faceted crystal cluster replace the box versions once nature.js is in. The canopies
// are leaf cards (clusters of single leaves, cut out by alpha) round a small inner mass (pines: drooping snowy boughs); Light gets lighter versions. Potato keeps the old boxes. Chunks already on screen are rebuilt once.
function ntModels(W){const D=window.FDNT;if(!D||!D.mesh||W.__ntm||(typeof SET!=='undefined'&&SET.quality==='potato'))return;W.__ntm=1;
  const f32=s=>{const t=atob(s),a=new Uint8Array(t.length);for(let i=0;i<t.length;i++)a[i]=t.charCodeAt(i);return new Float32Array(a.buffer)};
  const NG=k=>{const M=D.mesh[k];if(!M)return null;const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.BufferAttribute(f32(M.p),3));g.setAttribute('normal',new THREE.BufferAttribute(f32(M.nr),3));
    g.setAttribute('uv',new THREE.BufferAttribute(f32(M.uv),2));g.setAttribute('color',new THREE.BufferAttribute(f32(M.c),3));g.computeBoundingSphere();return g};
  const lo=(typeof SET!=='undefined'&&SET.quality==='light')?'_lo':'';
  try{for(const k of['oak','bigoak','pine']){const t=NG('tree_'+k+lo)||NG('tree_'+k);if(t&&W.trees[k])W.trees[k][1]=t}
    {const t=NG('trunk_dead');if(t&&W.trees.dead)W.trees.dead[1]=mergeG([t,tbox(.08,.3,.08,0,2.95,0,'#ff6a20')])}
    const tm=W.trees.oak&&W.trees.oak[0];
    if(tm&&D.leafcard&&!tm.__card){tm.__card=1;const ct=ntTex(D.leafcard.c),ob=tm.onBeforeCompile,ok=tm.customProgramCacheKey;   // leaf cards: uv.x>50 marks a card
      tm.onBeforeCompile=function(sh,r){if(ob)ob.call(this,sh,r);sh.uniforms.fdCard={value:ct};
        sh.fragmentShader='uniform sampler2D fdCard;\n'+sh.fragmentShader.replace('if (vColor.r > vColor.g * 1.02) texelColor = texture2D( fdBark, vUv ) * 1.55;','if (vColor.r > vColor.g * 1.02) texelColor = texture2D( fdBark, vUv ) * 1.55;\nif (vUv.x > 50.0) { texelColor = texture2D( fdCard, vUv - vec2(100.0, 0.0) ); if (texelColor.a < 0.5) discard; }')};
      tm.customProgramCacheKey=function(){return (ok?ok.call(this):'')+'|card'};tm.needsUpdate=true}
    {const P=k=>NG(k+lo)||NG(k),rg=P('rock'),pg=NG('peb'),bg=P('bush'),lg=NG('log');if(rg&&W.rockG)W.rockG=rg;if(pg&&W.pebG)W.pebG=pg;if(bg&&W.bushG)W.bushG=bg;if(lg&&W.logG)W.logG=lg}
    const c=NG('cactus');if(c&&W.trees.cactus)W.trees.cactus[1]=c;const x=NG('crystal');if(x&&W.trees.crystal)W.trees.crystal[1]=x}catch(e){console.warn('nature models',e);return}
  try{if(typeof WR!=='undefined'&&typeof WORLD!=='undefined'&&WORLD&&WORLD.g)for(const[k,g]of[...WR.ch]){WORLD.g.remove(g);for(const gg of(g.userData.geos||[]))gg.dispose();for(const o of g.children)if(o.isInstancedMesh&&o.dispose)o.dispose();WR.ch.delete(k)}}catch(e){console.warn('nature rebuild',e)}}
"""
i = g.find("function ntTrees(W){"); g = g[:i] + MODELS + g[i:]
# 4) the sun: a textured disc with corona and glow from sky.js (the stars are changed in index.html)
rep("const all=D.cloud.concat([D.moon]);", "const all=D.cloud.concat([D.moon]).concat(D.sun?[D.sun]:[]);")
rep("if(i<D.cloud.length)SKX.cl[i]=im;else SKX.moon=im;", "if(i<D.cloud.length)SKX.cl[i]=im;else if(i===D.cloud.length)SKX.moon=im;else SKX.sun=im;")
rep("w[0]==='c'?skxCloud(w[1],w[2]):skxMoon(w[1])", "w[0]==='c'?skxCloud(w[1],w[2]):w[0]==='s'?skxSun(w[1]):skxMoon(w[1])")
rep("{const f=skyMoonTex;skyMoonTex=function(){",
    "function skxSun(t){const im=SKX.sun;if(!im||!t||t.__skx)return;t.__skx=1;const c=document.createElement('canvas');c.width=im.naturalWidth;c.height=im.naturalHeight;c.getContext('2d').drawImage(im,0,0);t.image=c;t.minFilter=THREE.LinearFilter;t.needsUpdate=true}\n"
    "{const f=skySunTex;skySunTex=function(){const t=f.apply(this,arguments);try{if(SKX.on&&SKX.sun)skxSun(t);else SKX.wait.push(['s',t])}catch(e){}return t}}\n"
    "{const f=skyMoonTex;skyMoonTex=function(){")
open(f"{OUT}/giants.js", "w", encoding="utf-8").write(g)
report["giants.js"] = (round(os.path.getsize(f"{APP}/giants.js") / 1e6, 2), round(os.path.getsize(f"{OUT}/giants.js") / 1e6, 2))
print(json.dumps(report, indent=1))
