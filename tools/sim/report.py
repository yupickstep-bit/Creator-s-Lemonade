#!/usr/bin/env python3
"""Reads what simulated players wrote (tools/sim/run.sh: <folder>/<route>.jsonl and .log) and prints one readable report:
a table of the players, then what they ran into, sorted by how bad it is and how many of them met it, then each one's story.
    report.py <folder>                 the report
    report.py --line <folder> <route>  one line about one player
    report.py --selftest"""
import collections, json, os, re, statistics, sys

# the engine's own noise on a machine without a graphics card, and at the end of any run: not the game's
NOISE = re.compile(r"blend_shape|leaked at exit|still in use at exit|RID allocations|were leaked|Pages in use exist|ObjectDB|XServer|libXcursor|ALSA|pointer grab|XOpenIM|"
                   r"mouse cursor|xkb|fontconfig|Unrecognized UID", re.I)


def read(folder, route):
    L = []
    try:
        for s in open(os.path.join(folder, route + ".jsonl"), errors="replace"):
            try: L.append(json.loads(s))
            except ValueError: pass   # the last line of a run that was cut off
    except OSError: pass
    return L


def errors(folder, route):
    """{first words of an error: how often} from the log: the game's script errors, and what else the engine complains about"""
    script, other = collections.Counter(), collections.Counter()
    try: T = open(os.path.join(folder, route + ".log"), errors="replace").read().split("\n")
    except OSError: return script, other
    for i, s in enumerate(T):
        m = re.match(r"(SCRIPT ERROR|USER ERROR|ERROR|Parse Error|USER SCRIPT ERROR): *(.*)", s.strip())
        if not m: continue
        at = next((q.strip() for q in T[i + 1:i + 4] if q.strip().startswith("at:") or "res://" in q), "")
        words = m.group(2) + (" " + at if at else "")
        if NOISE.search(words): continue
        (script if "SCRIPT" in m.group(1) or "Parse" in m.group(1) else other)[words] += 1
    return script, other


def last(L):
    """the sums of a run: its last line, or for one that was cut off what its lines say"""
    E = next((d for d in reversed(L) if d["kind"] == "end"), None)
    if E: return E
    d = dict(L[-1]) if L else {"t": 0, "lv": 0, "coins": 0}
    n = collections.Counter(q["kind"] for q in L)
    d.update(words="cut off", minutes=round(d["t"] / 60, 1), deaths=n["death"], kills=sum(1 for q in L if q["kind"] == "fight" and q.get("won")), stuck=n["stuck"], gave_up=n["gave_up"], dull=n["dull"], slow=n["slow"],
             deepest=max([q["floor"] for q in L if str(q.get("place", "")).startswith("Depths")] or [0]), slowest=max([q.get("ms", 0) for q in L] or [0]))
    return d


def line(folder, route):
    E = last(read(folder, route)); s, o = errors(folder, route)
    return "%-9s %5.1f min, %d deaths, level %d, deepest floor %d, %d coins, stuck %d, gave up %d, dull %d, errors %d%s%s" % (route, E.get("minutes", 0), E.get("deaths", 0), E.get("lv", 0), E.get("deepest", 0),
        E.get("coins", 0), E.get("stuck", 0), E.get("gave_up", 0), E.get("dull", 0), sum(s.values()), " (+%d of the engine's)" % sum(o.values()) if o else "", "" if E["words"] == "time is up" else "  [%s]" % E["words"])


def clock(t): return "%d:%02d" % (int(t) // 60, int(t) % 60)
def digits(s): return re.sub(r"fetching a [^:]*", "fetching something", re.sub(r"-?\d+(\.\d+)?", "#", s))


def gist(s):
    """the same words for the same sort of message, whatever the thing or the lord is called"""
    return re.sub(r"^\S+ the .*?(has fallen!|awakens!)", r"a lord \1", re.sub(r"^(Material|Trophy material|Found|Picked up).*", r"\1 ...", digits(s)))


def ground(d):
    """where: a place that is the same for everyone (Aldmoor, the wild), or the kind of floor, which is laid out anew each time"""
    p = str(d.get("place", "?"))
    if p.startswith("Depths") or p.startswith("a Rank") or ", floor" in p or p == "a cave": return p
    return "%s (%d, %d)" % (p, round(d.get("x", 0) / 3) * 3, round(d.get("z", 0) / 3) * 3)


def starved(d): return d.get("from_disk", 0) > 200   # a frame while the machine was out of memory and read the program back from disk


class Finds:
    """what went wrong: groups of the same thing, met by so many players so often"""
    def __init__(self): self.G = {}
    def add(self, bad, title, route, d=None, words=""):
        F = self.G.setdefault(title, {"bad": bad, "who": collections.Counter(), "eg": []})
        F["who"][route] += 1; F["bad"] = max(F["bad"], bad)
        if len(F["eg"]) < 400: F["eg"].append((route, d, words))
    def sorted(self): return sorted(self.G.items(), key=lambda q: (-q[1]["bad"], -len(q[1]["who"]), -sum(q[1]["who"].values())))


HEAD = {"lost": "Lost: ", "no_way": "No way: ", "no_page": "Nothing opened: ", "no_prompt": "No prompt: ", "no_close": "A page that won't close: ", "dead_end": "Can't get out of a page: ",
        "error": "A route's own error: ", "cant": "Could not: ", "shut_out": "Shut out of a lord's hall: ", "unseen": "A message nobody got to see: ", "late": "A message that came late: "}


def kind(d):
    """one row for a sort of foe: bosses by title (their names are drawn by lot), the rest by body, whatever element they wear"""
    if d.get("boss"): return re.sub(r"^\S+ the ", "the ", d["foe"])
    return next((w + " " for w in ("Alpha", "Elder") if d["foe"].startswith(w)), "") + (d.get("body") or d["foe"])


def unfair(d):
    """what makes a death feel unfair, in words"""
    bl = d.get("blows", []); hp = d.get("max_hp", 100); why = []
    if bl:
        secs = bl[-1]["t"] - bl[0]["t"]
        if sum(q["lost"] for q in bl) >= 0.85 * hp and secs < 3.0: why.append("from full health in %.1f s" % secs)
        if bl[-1].get("far", 0) > 7: why.append("from %d m away" % bl[-1]["far"])
        top = max(q["lost"] for q in bl) / hp
        if top > 0.6: why.append("one blow took %d%% of the health" % (100 * top))
    if int(d.get("by_lv") or 0) >= d["lv"] + 4: why.append("level %s against %d" % (d["by_lv"], d["lv"]))
    return why


def finds(runs, logs):
    F = Finds(); fights = collections.defaultdict(list)
    for r, L in runs.items():
        for w, n in logs[r][0].items():
            for _ in range(n): F.add(5, "Script error: " + digits(w)[:220], r, None, w)
        for w, n in logs[r][1].items():
            for _ in range(n): F.add(2, "Engine error: " + digits(w)[:200], r, None, w)
        E = last(L)
        if E["words"] not in ("time is up", "the route is done"): F.add(4, "A run ended early: " + E["words"], r, E if "place" in E else None)
        M = [d["mb"] for d in L if d["kind"] == "minute"]
        if len(M) > 6:
            a, b = statistics.median(M[1:4]), statistics.median(M[-3:])
            if b > a * 1.35 and b - a > 150: F.add(3, "Memory keeps growing", r, L[-1], "%d MB after 2 minutes, %d MB at the end" % (a, b))
        for d in L:
            k, w = d["kind"], str(d["words"])
            if k == "death":
                why = unfair(d); bl = d.get("blows", [])
                F.add(4 if why else 3, "Killed by %s, %s" % (d.get("by"), re.sub(r"Aldmoor: .*", "Aldmoor", str(d.get("where") or d.get("place")))), r, d, "%s at level %d after %.0f s of fighting%s; the last 10 s: %s" % (
                    d.get("how"), d["lv"], d.get("fight_secs", 0), " (" + ", ".join(why) + ")" if why else "", ", ".join("%s -%d (%s)" % (q["by"], q["lost"], q["how"]) for q in bl[-6:])))
            elif k == "stuck": F.add(4, "Stuck: %s" % ground(d), r, d, w)
            elif k == "in_wall": F.add(4, "Stands inside something solid: %s" % ground(d), r, d, w)
            elif k == "bad": F.add(5, "A number that makes no sense", r, d, w)
            elif k == "gave_up": F.add(3, "Could not get there: %s, from %s" % (digits(w.split(" (still")[0]), ground(d).split(" (")[0]), r, d, w)
            elif k in HEAD: F.add({"no_prompt": 2, "error": 5, "unseen": 2, "late": 1}.get(k, 3), HEAD[k] + gist(w)[:150], r, d, "after %.0f s" % d["secs"] if k in ("late", "unseen") else w)
            elif k == "clash": F.add(2, "Words over other words, or out of their box: %s" % (d.get("page") or "while playing"), r, d, w)
            elif k == "runs": F.add(2, "Ran for its life: %s" % ground(d), r, d, w)
            elif k == "dull": F.add(3 if d.get("secs", 0) > 180 else 2, "Nothing happens for long: %s" % digits(str(d.get("doing", ""))), r, d, w)
            elif k == "quest_stuck": F.add(3, "Still undone after 8 minutes: " + w.split(": ", 1)[-1][:140], r, d, "doing: %s" % d.get("doing"))
            elif k == "slow" and starved(d): pass
            elif k == "slow":
                what = "just arrived, " + digits(str(d["place"]).split(":")[0].split(" (")[0]) if d.get("since_place", 9) < 3 else digits(w.split(": ", 1)[-1])
                F.add(4 if d["ms"] > 1000 else (3 if d["ms"] > 300 else 1), "A frame of over %s: %s" % ("a second" if d["ms"] > 1000 else ("0.3 s" if d["ms"] > 300 else "0.1 s"), what), r, d, "%d ms (%s)" % (d["ms"], d["place"]))
            elif k == "fight":
                n = kind(d); fights[(n, d["foe_lv"])].append((r, d))
                say = "%s, level %d, at level %d with %s: %.0f s, %d blows given, %d taken, %d%% of its health lost, %d potions" % (d["foe"], d["foe_lv"], d["lv"], d.get("with", "?"), d["secs"], d["given"], d["taken"], 100 * d["lost"], d["potions"])
                if d.get("boss"):
                    n = "a lord" if n.endswith(" Lord") else n   # (all the lords of a floor have the same health)
                    if d["won"] and d["secs"] < 6: F.add(3, "Falls in a few seconds: %s, level %d" % (n, d["foe_lv"]), r, d, say)
                    elif d["won"] and (d["secs"] > 90 or d["lost"] > 1.5): F.add(3, "A long, costly fight: %s, level %d" % (n, d["foe_lv"]), r, d, say)
                elif d["won"] and d["secs"] > 30: F.add(2, "An ordinary fight of over half a minute: %s" % n, r, d, say)
                elif d["lost"] > 0.6: F.add(3, "An ordinary foe that takes most of the health: %s" % n, r, d, say)
    return F, fights


def floors(runs):
    """{floor: a line for each player who stood there: level on arrival, seconds of the first stay, deaths, and whether its lord fell}"""
    out = collections.defaultdict(list)
    for L in runs.values():
        by = {}; now = None
        for d in L:
            m = re.match(r"Depths (\d+)$", str(d["words"])) if d["kind"] == "place" else None
            if d["kind"] in ("place", "end") and now: now.setdefault("secs", d["t"] - now["t"]); now = None
            if m and d.get("new"): now = by[int(m.group(1))] = {"lv": d["lv"], "t": d["t"], "deaths": 0, "lord": 0, "low": 1.0}
            if now: now["low"] = min(now["low"], d.get("low", 1.0))
            if d["kind"] in ("death", "fight"):
                m = re.match(r"Depths (\d+)$", str(d.get("place"))); q = by.get(int(m.group(1))) if m else None
                if q and d["kind"] == "death": q["deaths"] += 1
                if q and d.get("boss") and d.get("won"): q["lord"] = 1
        for n, q in by.items(): q.setdefault("secs", L[-1]["t"] - q["t"]); out[n].append(q)
    return out


def eg(F, n):
    """a few examples, from as many players as there are, none twice"""
    out, seen = [], set()
    F["eg"] = list({(r if d is None or d["kind"] != "clash" else "", digits(w) if d is None or d["kind"] == "clash" else id(d)): (r, d, w) for r, d, w in reversed(F["eg"])}.values())[::-1]
    for q in F["eg"]:
        if len(out) < n and q[0] not in seen: seen.add(q[0]); out.append(q)
    return out + [q for q in F["eg"] if not any(q is o for o in out)][:n - len(out)]


def report(folder):
    routes = sorted(f[:-6] for f in os.listdir(folder) if f.endswith(".jsonl"))
    runs = {r: read(folder, r) for r in routes}; logs = {r: errors(folder, r) for r in routes}
    P = print
    P("# %d simulated players\n" % len(routes))
    P("| player | minutes | level | deepest floor | deaths | kills | coins | stuck | gave up | dull | slow frames (worst) | MB | script errors | weapon | how it ended |"); P("|" + "---|" * 15)
    for r in routes:
        E = last(runs[r]); S = [d["ms"] for d in runs[r] if d["kind"] == "slow" and not starved(d)]
        P("| %s | %.1f | %d | %d | %d | %d | %d | %d | %d | %d | %d (%d ms) | %d | %d | %s | %s |" % (r, E.get("minutes", 0), E.get("lv", 0), E.get("deepest", 0), E.get("deaths", 0), E.get("kills", 0), E.get("coins", 0), E.get("stuck", 0), E.get("gave_up", 0),
            E.get("dull", 0), len(S), max(S or [0]), max([d.get("mb", 0) for d in runs[r]] or [0]), sum(logs[r][0].values()), E.get("weapon", "?"), E["words"]))
    F, fights = finds(runs, logs)
    P("\n## What they ran into\n\nWorst first; then by how many players met it. (5 broken, 4 bad, 3 worth a look, 2 small, 1 for the record.)\n")
    for title, f in F.sorted():
        n = sum(f["who"].values())
        P("**[%d] %s**: %d player%s, %d time%s" % (f["bad"], title, len(f["who"]), "" if len(f["who"]) == 1 else "s", n, "" if n == 1 else "s"))
        for r, d, w in eg(f, 12 if title.startswith("Words over") else (3 if f["bad"] > 2 else 1)):
            P("- %s%s%s" % (r, " at %s, %s (%d, %d)" % (clock(d["t"]), d.get("place"), d["x"], d["z"]) if d else "", ": " + w[:420] if w else ""))
        M = next((d["map"] for _, d, _ in f["eg"] if d and d.get("map")), None)
        if M and f["bad"] >= 4: P("\n```\n" + "\n".join(M) + "\n```\n(half-metre squares: # solid, . open, ~ water, ^ spikes, * its way, x where it goes, @ the player)")
        P()
    P("## The Depths, floor by floor\n\n| floor | players | level when first there (lowest, middle, highest) | minutes there, first time (middle) | least health there, first time (lowest, middle, highest) | died there | its lord felled |\n|" + "---|" * 7)
    for n, L in sorted(floors(runs).items()):
        w = [100 * q["low"] for q in L]
        P("| %d | %d | %d, %d, %d | %.1f | %d, %d, %d %% | %d | %d |" % (n, len(L), min(q["lv"] for q in L), statistics.median(q["lv"] for q in L), max(q["lv"] for q in L), statistics.median(q["secs"] for q in L) / 60, min(w), statistics.median(w), max(w), sum(q["deaths"] for q in L), sum(q["lord"] for q in L)))
    P()
    P("## Fights by foe and level\n\n| foe | level | fights | won | seconds (middle, longest) | blows given | blows taken | health lost (middle, most) | potions |\n|" + "---|" * 9)
    for (foe, lv), L in sorted(fights.items(), key=lambda q: (not q[1][0][1].get("boss"), q[0])):
        D = [d for _, d in L]; med = lambda k: statistics.median(d[k] for d in D)
        P("| %s | %d | %d | %d | %.0f, %.0f | %.0f | %.0f | %d%%, %d%% | %d |" % (foe, lv, len(D), sum(d["won"] for d in D), med("secs"), max(d["secs"] for d in D), med("given"), med("taken"), 100 * med("lost"), 100 * max(d["lost"] for d in D), sum(d["potions"] for d in D)))
    P("\n## Prices and purses\n")
    for r in routes:
        for d in runs[r]:
            if d["kind"] in ("trade", "shop") or (d["kind"] == "cant" and "coin" in str(d["words"])): P("- %s %s, %d coins in hand: %s" % (r, clock(d["t"]), d["coins"], str(d["words"])[:300]))
    P("\n## What the game says most\n")
    say = collections.Counter(); who = collections.defaultdict(set)
    for r in routes:
        for d in runs[r]:
            if d["kind"] in ("say", "banner", "tip"): w = digits(str(d["words"])); say[w] += 1; who[w].add(r)
    for s, n in say.most_common(40): P("- %d times, %d players: %s" % (n, len(who[s]), s[:200]))
    P("\n## Each one's story\n")
    for r in routes:
        P("### %s\n" % r)
        for d in runs[r]:
            if d["kind"] in ("plan", "older", "milestone", "level", "death", "back", "wears", "skills", "end", "quest", "cant", "gave_up", "runs") or (d["kind"] == "place" and d.get("new")) or (d["kind"] == "fight" and d.get("boss")):
                P("- %s [%s, level %d, %d health, %d coins] %s: %s" % (clock(d["t"]), d["place"], d["lv"], d["hp"], d["coins"], d["kind"], str(d["words"])[:260]))
        P()


def selftest():
    import contextlib, io, tempfile
    with tempfile.TemporaryDirectory() as t:
        base = {"x": 1, "z": 2, "place": "Depths 1", "floor": 1, "lv": 1, "hp": 50, "coins": 7}
        L = [dict(base, t=5, kind="place", words="Depths 1", new=True), dict(base, t=10, kind="stuck", words="3 m", map=["#@#"]), dict(base, t=20, kind="death", words="Rat", by="Rat", by_lv=9, how="struck", blows=[{"t": 19, "by": "Rat", "lost": 95, "how": "struck", "far": 1}], max_hp=100),
             dict(base, t=30, kind="fight", words="felled Rat", foe="Rime Rat", body="rat", foe_lv=1, won=True, secs=3, given=2, taken=1, lost=0.1, potions=0)]
        open(t + "/a.jsonl", "w").write("\n".join(map(json.dumps, L)) + '\n{"cut": ')
        open(t + "/a.log", "w").write("SCRIPT ERROR: Invalid access 12.\n   at: f (res://scripts/x.gd:3)\nERROR: 2 resources still in use at exit\n")
        s = line(t, "a"); assert "1 deaths" in s and "errors 1" in s and "cut off" in s and "engine" not in s, s
        F, fights = finds({"a": read(t, "a")}, {"a": errors(t, "a")})
        T = [k for k, _ in F.sorted()]; assert T[0].startswith("Script error") and F.G["Killed by Rat, Depths 1"]["bad"] == 4, T
        assert fights[("rat", 1)]
        o = io.StringIO()
        with contextlib.redirect_stdout(o): report(t)
        assert floors({"a": read(t, "a")})[1][0]["deaths"] == 1 and gist("Vorn the Imp Lord has fallen!") == "a lord has fallen!" and gist("Material: Flint") == "Material ..."
        assert "#@#" in o.getvalue() and "| rat | 1 | 1 | 1 |" in o.getvalue()
    print("REPORT OK")


if __name__ == "__main__":
    A = sys.argv[1:]
    if A[:1] == ["--line"]: print(line(A[1], A[2]))
    elif A[:1] == ["--selftest"]: selftest()
    elif A: report(A[0])
    else: print(__doc__)
