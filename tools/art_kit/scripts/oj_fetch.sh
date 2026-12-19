#!/bin/bash
# download Objaverse GLBs by uid into ext/objaverse/glb (untrusted data)
cd /home/claude/ext/objaverse; mkdir -p glb
for u in "$@"; do
  [ -s glb/$u.glb ] && continue
  p=$(python3 -I -c "import gzip,json,sys;print(json.load(gzip.open('object-paths.json.gz'))['$u'])")
  curl -sL -m 300 -o glb/$u.glb "https://huggingface.co/datasets/allenai/objaverse/resolve/main/$p"
done
