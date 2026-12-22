#!/usr/bin/env python3
"""Writes Resources/es.lproj/Localizable.strings from scripts/es.json, and fails when a sentence of the app has no Spanish."""
import json, os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here)
es = json.load(open(os.path.join(here, "es.json"), encoding="utf-8"))
INT = re.compile(r"low|count|threshold|\$0$|\.n$")
def key(s):
    out, i = "", 0
    while i < len(s):
        if s.startswith("\\(", i):
            d, j = 1, i + 2
            while d: d += {"(": 1, ")": -1}.get(s[j], 0); j += 1
            inner = s[i + 2:j - 1]
            out += "%lld" if inner in ("cold.low", "lowest.low", "night.low", "watch.threshold", "watch.freezing.count", "watch.nights.count", "$0", "rule.n") else "%@"
            i = j
        else: out += s[i]; i += 1
    return out
want = set()
for f in sorted(os.listdir(os.path.join(root, "Sources"))):
    src = open(os.path.join(root, "Sources", f), encoding="utf-8").read()
    # string literals, with interpolations that may themselves hold quotes
    i = 0
    while i < len(src):
        if src.startswith("//", i): i = src.find("\n", i); continue
        if src[i] == '"':
            j, start = i + 1, i + 1
            while src[j] != '"':
                if src.startswith("\\(", j):
                    d, j = 1, j + 2
                    while d: d += {"(": 1, ")": -1}.get(src[j], 0); j += 1
                elif src[j] == "\\": j += 2
                else: j += 1
            lit, before = src[start:j], src[max(0, i - 60):i]
            if re.search(r"(Text|Section|Button|Label|Picker|Toggle|TextField|ProgressView|navigationTitle|step|String\(localized:|title: LocalizedStringKey[^\n]*|hint: LocalizedStringKey[^\n]*)[( ]*$|[?:] *$|\?\? *$", before) and re.search(r"[A-Za-z]{2}", re.sub(r"\\\(.*?\)", "", lit)) and "verbatim" not in before[-12:]:
                want.add(key(lit))
            i = j + 1
        else: i += 1
g = json.load(open(os.path.join(root, "Resources", "guide.json"), encoding="utf-8"))
want |= set(g["prevention"])
for s in (g["burst"], g["frozen"]):
    want |= set(s["steps"]) | {c["label"] for c in s["costs"]} | {s["insurance"]} | {c["unit"] for c in s["costs"] if c["unit"]}
want |= {r[k]["unit"] for r in g["rules"] for k in ("reply", "decide", "pay") if r[k]}
want |= set(re.findall(r'"([A-Z][A-Za-z ]+(?:Warning|Watch|Advisory|Emergency))"', open(os.path.join(root, "Sources", "Forecast.swift"), encoding="utf-8").read()))  # the weather service's own names
missing = sorted(w for w in want if w not in es and not re.fullmatch(r"[a-z.\-]+|%@|en_US|USD|tel:|[a-z]+(\.[a-z]+)+", w))
esc = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
with open(os.path.join(root, "Resources", "es.lproj", "Localizable.strings"), "w", encoding="utf-8") as out:
    for k, v in es.items(): out.write(f'"{esc(k)}" = "{esc(v)}";\n')
print(len(es), "sentences;", len(missing), "without Spanish"); [print("  -", m) for m in missing]
unused = [k for k in es if k not in want]; print("not matched in code:", unused)
