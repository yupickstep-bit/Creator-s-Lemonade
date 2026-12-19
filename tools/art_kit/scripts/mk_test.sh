#!/bin/bash
# test copy of the working game: every file linked, index.html with a debug hook into the game's own scope
cd /home/claude/wtest && find . -maxdepth 1 -type l -delete
for f in /home/claude/work/*; do b=$(basename "$f"); [ "$b" != index.html ] && ln -sf "$f" "$b"; done
python3 -c "
s=open('/home/claude/work/index.html').read(); a='if(window.FD_GIANTS_MOD)try{'; assert s.count(a)==1
open('/home/claude/wtest/index.html','w').write(s.replace(a,'window.__g=x=>eval(x);'+a))"
