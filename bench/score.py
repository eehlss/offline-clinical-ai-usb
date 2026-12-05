"""Score server_eval answers against the simple automatic checks in items.json (no LLM judge).
Usage: python score.py ../results/server_eval.json  ->  prints per-item pass/fail and writes ../results/quality_scores.csv
Checks: every regex in "all" must match (case-insensitive); no regex in "none" may match; "bullets" = exact number of '- ' lines;
"words_max" = answer length limit. A pass means "matches the expected key", not "clinically correct or safe".
"""
import csv, json, re, sys, os

def strip_think(text):
    text = text or ""
    text = re.sub(r"<think>.*?</think>", "", text, flags=re.S)
    return text.strip()

def check(item, answer):
    a = strip_think(answer)
    if not a:
        return False, "empty answer"
    for pat in item.get("all", []):
        if not re.search(pat, a, re.I | re.S):
            return False, f"missing /{pat}/"
    for pat in item.get("none", []):
        if re.search(pat, a, re.I):
            return False, f"forbidden /{pat}/"
    if "bullets" in item:
        n = len([l for l in a.splitlines() if l.strip().startswith("- ")])
        other = [l for l in a.splitlines() if l.strip() and not l.strip().startswith("- ")]
        if n != item["bullets"] or other:
            return False, f"bullets={n}, other_lines={len(other)}"
    if "words_max" in item and len(a.split()) > item["words_max"]:
        return False, f"too long ({len(a.split())} words)"
    return True, "ok"

def main(path):
    here = os.path.dirname(os.path.abspath(__file__))
    items = {i["id"]: i for i in json.load(open(os.path.join(here, "items.json"), encoding="utf-8"))}
    data = json.load(open(path, encoding="utf-8"))
    rows = []
    for rec in data:
        if not rec.get("items"):
            continue
        for r in rec["items"]:
            ok, why = check(items[r["id"]], r.get("content"))
            rows.append({"model": rec["label"], "item": r["id"], "category": items[r["id"]]["cat"], "pass": int(ok), "why": why,
                         "finish": r.get("finish"), "completion_tokens": r.get("completion_tokens"), "wall_s": r.get("wall_s")})
    out = os.path.join(os.path.dirname(path), "quality_scores.csv")
    with open(out, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    for m in sorted({r["model"] for r in rows}):
        rr = [r for r in rows if r["model"] == m]
        print(f"{m}: {sum(r['pass'] for r in rr)}/{len(rr)}  fails: " + ", ".join(f"{r['item']}({r['why']})" for r in rr if not r['pass']))

if __name__ == "__main__":
    main(sys.argv[1])
