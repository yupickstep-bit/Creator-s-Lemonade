#!/bin/bash
# Simulated players (tests/simplay.gd), any number at the same time: each has its route, its own small screen (without one the
# game can't hold the mouse), its own user folder (kept in <folder>/user) and its own log. Waits for all of them, prints a line for each, and writes
# the report (tools/sim/report.py) into the folder.
#   tools/sim/run.sh [-m 30: minutes of game time] [-s 1: seed] [-j 20: at once] [-o folder] [-r 0: minutes of real time, 0 = by itself] [-k] route ... | all
# -k: let Linux share what the games hold alike (textures, models) while they run: KSM, a switch of the whole machine; it is put
#     back at the end. Twenty at once need it on 16 GB.
# A game takes about 0.7 GB. One is started only while there is room; if memory runs out later the youngest is stopped and
# played again at the end, so that Linux doesn't stop somebody else's program.
cd "$(dirname "$0")/../.." || exit 1
MIN=30; SEED=1; AT=20; OUT=/tmp/sim-$(date +%m%d-%H%M); REAL=0; KSM=0
while getopts "m:s:j:o:r:k" o; do case $o in m) MIN=$OPTARG;; s) SEED=$OPTARG;; j) AT=$OPTARG;; o) OUT=$OPTARG;; r) REAL=$OPTARG;; k) KSM=1;; *) exit 1;; esac; done
shift $((OPTIND - 1))
R=("$@"); [ "$1" = all ] && R=($(grep -oP '^\t"\K[a-z0-9_]+(?=": \{"words")' tests/sim/routes.gd))
[ ${#R[@]} = 0 ] && { grep '^#  ' "$0"; exit 1; }
G=${GODOT:-/opt/godot/run/godot}; [ -x "$G" ] || G=godot
[ "$REAL" = 0 ] && REAL=$(python3 -c "print(int(12 + $MIN * (1.5 + 0.35 * min($AT, ${#R[@]}))))")
mkdir -p "$OUT/user" && OUT=$(realpath "$OUT") || exit 1
free_mb() {   # what the machine has left, or the group these games run in (a container) if that is less
	local a d; a=$(awk '/^MemAvailable/{print int($2/1024)}' /proc/meminfo); d=/sys/fs/cgroup/memory$(grep -oP ':memory:\K.*' /proc/self/cgroup)
	[ -r "$d/memory.limit_in_bytes" ] && a=$(awk -v a="$a" -v l="$(cat "$d/memory.limit_in_bytes")" '/^total_rss /{f = int((l - $2) / 1048576); print (f < a ? f : a)}' "$d/memory.stat")
	echo "$a"
}
was=$(cat /sys/kernel/mm/ksm/run 2>/dev/null); PRE=()
if [ $KSM = 1 ] && [ -w /sys/kernel/mm/ksm/run ]; then
	echo 1000 > /sys/kernel/mm/ksm/pages_to_scan; echo 1 > /sys/kernel/mm/ksm/run
	PRE=(python3 -c 'import ctypes, os, sys; ctypes.CDLL(None).prctl(67, 1, 0, 0, 0); os.execvp(sys.argv[1], sys.argv[1:])')   # PR_SET_MEMORY_MERGE
fi
export MALLOC_ARENA_MAX=2 MALLOC_MMAP_THRESHOLD_=65536   # some 60 MB less for each, and what they hold alike lies alike, page by page
declare -A PID X
stop_all() { for r in "${!PID[@]}"; do kill "${PID[$r]}" "${X[$r]}" 2>/dev/null; done; [ $KSM = 1 ] && { echo "${was:-0}" > /sys/kernel/mm/ksm/run; echo 100 > /sys/kernel/mm/ksm/pages_to_scan; }; }
trap 'stop_all; exit 130' INT TERM
n=300
start() {   # one player on route $1
	local r=$1
	while [ -e /tmp/.X11-unix/X$n ] || [ -e /tmp/.X$n-lock ]; do n=$((n + 1)); done
	Xvfb :$n -screen 0 1280x800x24 -nolisten tcp > /dev/null 2>&1 & X[$r]=$!
	local d=$n u; n=$((n + 1)); u=$(mktemp -d "$OUT/user/$r.XXXX")   # a new folder each time: nothing of an earlier run is in it
	mkdir -p "$u/godot/app_userdata/Creator's Lemonade"   # Low from the first moment: nothing finer is loaded just to be thrown away
	echo '{"quality": "potato", "musicV2": true, "themeV2": true}' > "$u/godot/app_userdata/Creator's Lemonade/settings.json"
	( sleep 1; export DISPLAY=:$d XDG_DATA_HOME="$u" ROUTE=$r MIN=$MIN SEED=$SEED SIM_OUT="$OUT/$r.jsonl" SIM_REAL=$REAL
	  exec timeout -k 20 $(((REAL + 5) * 60)) nice -n 5 "${PRE[@]}" "$G" --display-driver x11 --rendering-driver dummy --fixed-fps 30 --audio-driver Dummy --path . -- --simplay ) > "$OUT/$r.log" 2>&1 &
	PID[$r]=$!; last=$r; at=$SECONDS
}
Q=("${R[@]}"); last=""; at=-99
while [ ${#Q[@]} -gt 0 ] || [ ${#PID[@]} -gt 0 ]; do
	for r in "${!PID[@]}"; do
		kill -0 "${PID[$r]}" 2>/dev/null && continue
		kill "${X[$r]}" 2>/dev/null; wait "${PID[$r]}" "${X[$r]}" 2>/dev/null
		unset "PID[$r]" "X[$r]"
		python3 -I tools/sim/report.py --line "$OUT" "$r"
	done
	if [ ${#Q[@]} -gt 0 ] && [ ${#PID[@]} -lt "$AT" ] && [ $((SECONDS - at)) -ge 6 ] && [ "$(free_mb)" -gt 1700 ]; then start "${Q[0]}"; Q=("${Q[@]:1}"); fi
	if [ "$(free_mb)" -lt 450 ] && [ -n "$last" ] && [ -n "${PID[$last]}" ] && [ ${#PID[@]} -gt 1 ]; then
		echo "$last: stopped, the machine has only $(free_mb) MB left; it plays again when there is room"
		kill "${PID[$last]}" "${X[$last]}"; wait "${PID[$last]}" 2>/dev/null; unset "PID[$last]" "X[$last]"; Q+=("$last"); at=$SECONDS; last=""; sleep 4
	fi
	sleep 1
done
stop_all
python3 -I tools/sim/report.py "$OUT" > "$OUT/report.md" && echo "the report: $OUT/report.md"
