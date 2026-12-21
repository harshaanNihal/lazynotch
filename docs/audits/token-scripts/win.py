import os, sys; sys.path.insert(0,'.')
from sub import scan
P = os.path.expanduser(os.path.join(os.environ.get("CLAUDE_CONFIG_DIR", "~/.claude"), "projects/-Users-you-workspace-lazynotch"))
for sid,lo,hi,name in [("060d045f-b277-44a5-b74e-0fd8a625e60e","2026-12-11T12:40","2026-12-11T17:45","main 12-11 polish"),
 ("8466e281-75a7-4dcc-b039-c4b35e90ba69","2026-12-12T10:30","2026-12-12T12:30","main 0.18 critique/audit"),
 ("8466e281-75a7-4dcc-b039-c4b35e90ba69","2026-12-13T07:30","2026-12-13T09:40","main 0.18 polish build"),
 ("8466e281-75a7-4dcc-b039-c4b35e90ba69","2026-12-13T09:40","2026-12-13T12:15","main 0.18.1+lab+0.19"),
 ("8466e281-75a7-4dcc-b039-c4b35e90ba69","2026-12-13T12:15","2026-12-13T16:00","main swarm")]:
    mod,tot,cu,t0,t1,calls=scan(f"{P}/{sid}.jsonl",lo,hi)
    print(f"{name:28} proc {sum(tot)/1e6:6.1f}M out {tot[3]/1e3:5.0f}k cu {cu/1e6:5.2f}M calls {calls} {t0} {t1}")
