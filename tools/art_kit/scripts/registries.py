"""Static audit: pull every UPPERCASE registry literal out of the game's code and list its entries."""
import re, json, sys
src = open('index_html.txt').read() + '\n' + open('giants_js.txt').read()
def literal(s, i):
    open_c = s[i]; close_c = {'[': ']', '{': '}'}[open_c]; d = 0; j = i; q = None
    while j < len(s):
        c = s[j]
        if q:
            if c == '\\': j += 2; continue
            if c == q: q = None
        elif c in '"\'`': q = c
        elif c in '[{(': d += 1
        elif c in ']})':
            d -= 1
            if d == 0: return s[i:j + 1]
        j += 1
    return s[i:i + 2000]
def top_keys(lit):
    """keys at depth 1 of an object literal"""
    out = []; d = 0; q = None; i = 1; tok = ''
    while i < len(lit) - 1:
        c = lit[i]
        if q:
            if c == '\\': i += 2; continue
            if c == q: q = None
            i += 1; continue
        if c in '"\'`': q = c
        if c in '[{(': d += 1
        elif c in ']})': d -= 1
        if d == 0:
            m = re.match(r'\s*,?\s*["\']?([A-Za-z_$][\w$]*)["\']?\s*:', lit[i:])
            if m and (i == 1 or lit[i] == ',' or lit[i - 1] in '{,\n '): out.append(m.group(1)); i += m.end(); continue
        i += 1
    return out
res = {}
for m in re.finditer(r'(?:^|[\s;(])(?:const|let|var)\s+([A-Z][A-Z0-9_]+)\s*=\s*([\[{])', src):
    nm = m.group(1); lit = literal(src, m.end() - 1)
    names = re.findall(r'(?<![\w$])(?:n|name|title|nm)\s*:\s*["\']([^"\']{2,60})["\']', lit)
    names += re.findall(r'"(?:n|name|title)"\s*:\s*"([^"]{2,60})"', lit)
    keys = top_keys(lit) if lit[0] == '{' else []
    if lit[0] == '[' and not names: names = re.findall(r'^\[\s*["\']([^"\']+)["\']', lit) and re.findall(r'["\']([^"\']{2,40})["\']', lit[:3000])[:200]
    res.setdefault(nm, {"len": len(lit), "keys": keys[:300], "names": names[:400]})
json.dump(res, open('registries.json', 'w'), indent=0)
print(len(res))
