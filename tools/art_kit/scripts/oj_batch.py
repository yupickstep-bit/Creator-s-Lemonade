"""candidate sheets for many creatures: python3 oj_batch.py groupname "id:term term|term2" ...  -> out/cand/<group>_<id>.jpg"""
import sys, subprocess, os, json
group = sys.argv[1]; os.makedirs("/home/claude/out/cand", exist_ok=True)
for spec in sys.argv[2:]:
    cid, qs = spec.split(":", 1); uids = []
    for q in qs.split("|"):
        for anim in ("1", ""):
            r = subprocess.run(["python3", "-I", "/home/claude/scripts/oj_search.py"] + q.split(), env=dict(os.environ, ANIM=anim, N=os.environ.get("PER", "5")), capture_output=True, text=True)
            for l in r.stdout.splitlines()[:-1]:
                u = l.split()[1]
                if u not in uids: uids.append(u)
    uids = uids[:int(os.environ.get('MAXU', '8'))]
    out = f"/home/claude/out/cand/{group}_{cid}.jpg"
    if uids and not os.path.exists(out): subprocess.run(["python3", "/home/claude/scripts/oj_sheet.py", out] + uids, capture_output=True)
    print(cid, len(uids), flush=True)
