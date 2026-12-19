"""Batch 1: three graphics settings, Low / Medium / High, on the fresh game (work/).
Internally the game keeps its tier names: Low = 'potato' (frame rate first), Medium = 'full' (full detail near,
simpler far away), High = 'high' (maximum). 'light' is retired: saved settings move to Low.
Adds distance-based animation thinning on Low and Medium, 3D hands and animals on Low, and a one-step auto drop."""
import sys
W = "/home/claude/work/"
t = open(W + "index.html", encoding="utf-8").read()
def rep(old, new, n=1):
    global t
    c = t.count(old); assert c == n, (c, old[:100]); t = t.replace(old, new)

# 1. settings: default, migration (v3), and the menu
rep("Math.max(screen.width,screen.height)<1100?'light':'full'", "Math.max(screen.width,screen.height)<1100?'potato':'full'")
rep("if(SET.v!==2){SET.quality=SDEF.quality;SET.v=2}",
    "if(SET.v!==2&&SET.v!==3){SET.quality=SDEF.quality}if(SET.quality==='light')SET.quality='potato';if(!['potato','full','high'].includes(SET.quality))SET.quality='full';SET.v=3;")
rep("[['potato','Low (very old or weak computers)'],['light','Medium (phones, tablets, Chromebooks)'],['full','High'],['high','Ultra (strong computers)']]",
    "[['potato','Low: frame rate first'],['full','Medium: full detail near you, simpler far away'],['high','High: maximum quality']]")
# 2. the slow-game safety net steps down one setting at a time (High to Medium to Low), never to the retired Light
rep("if(S&&!S.paused&&fpsV<20&&SET.quality!=='light'){S.slow=(S.slow||0)+1;if(S.slow>=4){SET.quality='light';applySettings();S.slow=0;say('The game was running slowly, so it switched to Medium graphics. You can change this in Settings.')}}",
    "if(S&&!S.paused&&fpsV<20&&SET.quality!=='potato'){S.slow=(S.slow||0)+1;if(S.slow>=4){SET.quality=SET.quality==='high'?'full':'potato';try{store.set('fd-settings',SET)}catch(_){}applySettings();S.slow=0;say('The game was running slowly, so it switched to '+(SET.quality==='full'?'Medium':'Low')+' graphics. You can change this in Settings.')}}")
# 3. Low keeps the 3D hands (cheap) and the animals (fewer of them)
rep("FDH.on=(fd3dOn()||SET.quality==='light')&&", "FDH.on=(fd3dOn()||SET.quality==='light'||SET.quality==='potato')&&")
rep("function fdFaunaOn(){return fdBodyOn()&&!!WORLD&&(SET.quality==='full'||SET.quality==='high'||SET.quality==='light')}",
    "function fdFaunaOn(){return fdBodyOn()&&!!WORLD&&(SET.quality==='full'||SET.quality==='high'||SET.quality==='light'||SET.quality==='potato')}")
# 4. Low textures are 256 px (were 128)
rep("potato: { size: 128, bake: 1, maps: ['map'], detail: 0, material: 'lambert' },", "potato: { size: 256, bake: 1, maps: ['map'], detail: 0, material: 'lambert' },")
# 5. distance-based animation: far bodies update less often on Low and Medium (High: every body, every frame)
rep("""      update(dt) {
        if (!st.cur) return;
        st.t += dt * st.speed;""", """      update(dt) {
        if (!st.cur) return;
        const L = root.__fdLod;   // [near, mid, far] in tiles, or null on High
        if (L && root.__fdCam) { const o = rig.root || rig.mesh; if (o && o.matrixWorld) { const e = o.matrixWorld.elements, c = root.__fdCam, d = Math.hypot(e[12] - c.x, e[13] - c.y, e[14] - c.z),
            n = d < L[0] ? 1 : d < L[1] ? 2 : d < L[2] ? 4 : 8; st.acc = (st.acc || 0) + dt; st.k = (st.k || 0) + 1; if (n > 1 && st.k % n) return; dt = st.acc; st.acc = 0; } }
        st.t += dt * st.speed;""")
# 6. the distances for each setting, and the camera the animator measures from
LOD = "window.__fdCam=cam.position;window.__fdLod={potato:[10,22,40],full:[18,36,64]}[SET.quality]||null;"
rep("function applySettings(){try{auVol()}catch(_){}", "function applySettings(){try{auVol()}catch(_){}try{" + LOD + "}catch(_){}")
rep("document.getElementById('pause').onclick=()=>{S.paused=!S.paused};", "try{" + LOD + "}catch(_){}document.getElementById('pause').onclick=()=>{S.paused=!S.paused};")
open(W + "index.html", "w", encoding="utf-8").write(t)
print("ok")
