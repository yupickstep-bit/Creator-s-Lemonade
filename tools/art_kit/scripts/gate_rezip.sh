#!/bin/bash
# Re-zip the Gate pack once armour icons and the final zips are done (adds icons/armour and item_icons.gd)
cd /home/claude
while pgrep -f "v2_final.sh|armour_icons.sh|boss_all.sh" >/dev/null; do sleep 60; done
cd godot_pack && rm -f ../out/Creators_Lemonade_Godot_8_gate_pack.zip
zip -qr ../out/Creators_Lemonade_Godot_8_gate_pack.zip assets/textures/gate assets/icons scripts/gate scripts/items/item_icons.gd docs/Gate_Dungeon_Pack.md assets/models/creatures/boss_* data/creatures.json
ls -la ../out/Creators_Lemonade_Godot_8_gate_pack.zip; echo GATEREZIPDONE
