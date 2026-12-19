#!/bin/bash
# Zip the Yornlands pack after everything else is done
cd /home/claude
while pgrep -f "v2_final.sh|yorn_props.sh|anelse_all.sh" >/dev/null; do sleep 60; done
cd godot_pack
rm -f ../out/Creators_Lemonade_Godot_9_yornlands.zip
zip -qr ../out/Creators_Lemonade_Godot_9_yornlands.zip docs/Yornlands_Pack.md scripts/yorn scripts/creatures/mount_horse.gd data/looks.json data/armour_items.json data/creatures.json \
  assets/models/yorn assets/textures/yorn assets/models/items/anelse assets/icons/anelse \
  assets/models/creatures/mount_courser assets/models/creatures/mount_warhorse assets/models/creatures/mount_duskmane assets/models/creatures/mount_horse \
  assets/models/creatures/gb_* assets/models/armour/varrow_* assets/models/armour/saelith_* 2>/dev/null
ls -la ../out/Creators_Lemonade_Godot_9_yornlands.zip
echo YORNZIPDONE
