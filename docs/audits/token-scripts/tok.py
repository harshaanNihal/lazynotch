import json, os, sys, glob, collections
P = os.path.expanduser(os.path.join(os.environ.get("CLAUDE_CONFIG_DIR", "~/.claude"), "projects"))
def usage(path):
    seen=set(); by=collections.defaultdict(lambda:[0,0,0,0,0]); t0=t1=None
    for line in open(path, errors="ignore"):
        try: d=json.loads(line)
        except: continue
        ts=d.get("timestamp")
        if ts: t0=t0 or ts; t1=ts
        m=d.get("message") or {}
        if d.get("type")!="assistant" or not isinstance(m,dict) or "usage" not in m: continue
        key=(m.get("id"), d.get("requestId"))
        if key in seen: continue
        seen.add(key); u=m["usage"]; mod=(m.get("model") or "?").replace("claude-","")
        r=by[mod]; r[0]+=u.get("input_tokens",0); r[1]+=u.get("cache_creation_input_tokens",0); r[2]+=u.get("cache_read_input_tokens",0); r[3]+=u.get("output_tokens",0); r[4]+=1
    return by,t0,t1
projs=[p for p in os.listdir(P) if "notch" in p.lower()]
print("projects:",projs)
for proj in projs:
  for f in sorted(glob.glob(f"{P}/{proj}/*.jsonl"), key=os.path.getmtime):
    sid=os.path.basename(f)[:-6]
    by,t0,t1=usage(f)
    first=""
    for line in open(f,errors="ignore"):
        try: d=json.loads(line)
        except: continue
        if d.get("type")=="user" and isinstance(d.get("message",{}).get("content"),str):
            first=d["message"]["content"][:90].replace("\n"," "); break
    sub=collections.defaultdict(lambda:[0,0,0,0,0]); n=0; descs=collections.Counter()
    for sf in glob.glob(f"{P}/{proj}/{sid}/subagents/*.jsonl"):
        n+=1; b,_,_=usage(sf)
        mf=sf[:-6]+".meta.json"
        try: descs[json.load(open(mf)).get("description","?")[:40]]+=1
        except: pass
        for k,v in b.items():
            for i in range(5): sub[k][i]+=v[i]
    def fmt(by):
        return "; ".join(f"{k}: in {v[0]/1e3:.0f}k cw {v[1]/1e6:.2f}M cr {v[2]/1e6:.1f}M out {v[3]/1e3:.0f}k ({v[4]} calls)" for k,v in sorted(by.items()))
    print(f"\n== {proj[-20:]} {sid[:8]} {t0} → {t1}\n  first: {first}\n  MAIN: {fmt(by)}\n  SUBAGENTS ({n}): {fmt(sub)}")
    if descs: print("  sub descs:", "; ".join(f"{k}×{c}" for k,c in descs.most_common(25)))
