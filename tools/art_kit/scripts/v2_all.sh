#!/bin/bash
# Creatures v2 overnight queue: resumable (b4v2/done_<id> markers). Log: /tmp/v2all.log
cd /home/claude
mark() { touch b4v2/done_$1; echo "OK $1 $(date +%T)"; }
done_() { [ -f b4v2/done_$1 ]; }
tex() { case $1 in mount_*|bear|cow|dr_*|dragon|w_*|kraken|spiderq|serpent|troll|ogre|minotaur|demon|golem) echo 2048;; *) echo 1024;; esac; }
sdf() {  # id tris rigscript
  local id=$1 tris=$2 rig=$3
  done_ $id && return
  rm -f b4v2/${id}_low.glb
  timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- $id $tris $(tex $id) 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${id}_low.glb ] || { echo "FAIL bake $id"; return; }
  timeout 3000 bl/bin/python scripts/$rig.py -- $id $tris 2>&1 | grep -i "verts\|Trace\|Error:" | head -3
  [ godot_pack/assets/models/creatures/$id/$id.glb -nt b4v2/${id}_low.glb ] && mark $id || echo "FAIL rig $id"
}
mh() { done_ $1 && return; python3 scripts/v2_mhmon.py $1 >/dev/null; timeout 7000 bl/bin/python scripts/v2_build_mh.py -- $1 2048 3 2>&1 | grep -i "DONE\|Trace\|Error:"; mark $1; }
echo "start $(date +%T)"
# showcase: horse and the great dragon
if ! done_ mount_horse; then
  python3 scripts/v2_quad.py mount_horse && cp b4v2/mount_horse_joints.json b4/horse_joints.json
  timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- mount_horse 10000 2048 2>&1 | grep -i "DONE\|Trace\|Error:"
  timeout 3000 bl/bin/python scripts/b4_horse_rig.py 2>&1 | grep -i "verts\|Trace\|Error:" | head -3; mark mount_horse
fi
[ -f b4/dr_great_raw.npz ] || python3 scripts/b4_dragon_mesh.py dr_great
sdf dr_great 16000 b4_gen_rig
SPP=32 timeout 1500 bl/bin/python scripts/v2_show.py -- out/v2_horse.jpg godot_pack/assets/models/creatures/mount_horse/mount_horse.glb idle:1 gallop:6 >/dev/null 2>&1
SPP=32 timeout 1500 bl/bin/python scripts/v2_show.py -- out/v2_dragon.jpg godot_pack/assets/models/creatures/dr_great/dr_great.glb idle_breathe:1 fly_flap:8 >/dev/null 2>&1
echo SHOWCASE_DONE
# humanoid monsters
for m in gnome ogre imp; do mh $m; done
for m in kobold minotaur demon golem skeleton lich; do sdf $m 12000 b4_hum_rig; done
# four-legged animals
for a in pet_wolf mount_wolf fox dog cat mount_panther deer mount_stag cow sheep goat pig boar bear rat rabbit; do sdf $a 9000 b4_quad_rig; done
# dragons
for d in dragon dr_wyvern dr_drake dr_hydra dr_hydra5 w_fire w_ice w_storm w_earth w_venom w_shadow w_tide w_wind w_crystal w_magma w_bone w_sun w_god_space w_god_time w_god_wealth w_god_ruler mount_dragon mount_drake; do
  [ -f b4/${d}_raw.npz ] || python3 scripts/b4_dragon_mesh.py $d
  sdf $d $(case $d in w_god*|dr_hydra5) echo 18000;; *) echo 14000;; esac) b4_gen_rig
done
# birds, small monsters, sea creatures
for b in hen rooster raven owl eagle duck; do sdf $b 6000 b4_bird_rig; done
for m in slime skull eye gazer shroom spider spiderq beetle worm bat pet_bat dummy shark piranha eel serpent jelly crab kraken; do sdf $m 8000 b4_gen_rig; done
echo ALLV2DONE $(date +%T)
