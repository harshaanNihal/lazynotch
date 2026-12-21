import json, glob, sys, os
sys.path.insert(0, os.path.dirname(__file__))
P = os.path.expanduser(os.path.join(os.environ.get("CLAUDE_CONFIG_DIR", "~/.claude"), "projects/-Users-you-workspace-lazynotch"))
W={"haiku":0.2,"sonnet":0.6,"opus":1.0,"fable":1.0}
def scan(path, lo=None, hi=None):
    seen=set(); tot=[0,0,0,0]; cu=0; mod="?"; t0=t1=None; calls=0
    for line in open(path,errors="ignore"):
        try: d=json.loads(line)
        except: continue
        m=d.get("message") or {}
        if d.get("type")!="assistant" or not isinstance(m,dict) or "usage" not in m: continue
        ts=d.get("timestamp","")
        if lo and ts<lo: continue
        if hi and ts>hi: continue
        k=(m.get("id"),d.get("requestId"))
        if k in seen: continue
        seen.add(k); u=m["usage"]; md=m.get("model","?")
        if "synthetic" in md: continue
        mod=md.replace("claude-","").split("-")[0]; calls+=1
        a=[u.get("input_tokens",0),u.get("cache_creation_input_tokens",0),u.get("cache_read_input_tokens",0),u.get("output_tokens",0)]
        for i in range(4): tot[i]+=a[i]
        cu+=W.get(mod,1)*(a[0]+1.25*a[1]+0.1*a[2]+5*a[3])
        t0=t0 or ts; t1=ts
    return mod,tot,cu,t0,t1,calls
for sid in (sys.argv[1:] if __name__=="__main__" else []):
    rows=[]
    for sf in glob.glob(f"{P}/{sid}*/subagents/*.jsonl"):
        try: desc=json.load(open(sf[:-6]+".meta.json")).get("description","?")
        except: desc="?"
        mod,tot,cu,t0,t1,calls=scan(sf)
        if calls: rows.append((t0,desc,mod,tot,cu,calls))
    rows.sort()
    for t0,desc,mod,tot,cu,calls in rows:
        print(f"{sid[:4]}|{t0[:16]}|{desc[:42]:42}|{mod:6}|proc {sum(tot)/1e6:6.2f}M|out {tot[3]/1e3:5.0f}k|cu {cu/1e6:5.2f}M|{calls}")
