import sys; sys.path.insert(0,'/tmp/themes3-auditor')
from cm import *
P['phosphor']=dict(ground=H('#04100A'),well=H('#0C2116'),ink=H('#C4FFDA'),sec=H('#86D6A7'),dim=H('#4C8F6B'),dimText=H('#68B88A'),deep=H('#37694D'),aliveFill=H('#33FF7E'),aliveInk=H('#33FF7E'),nyInk=AMBER,fault=H('#FF6464'),light=False)
P['constellation']=dict(ground=H('#07060E'),well=H('#191536'),ink=H('#ECE8FA'),sec=H('#B4ADD0'),dim=H('#807E93'),dimText=H('#9C94C4'),deep=H('#5D5979'),aliveFill=H('#C48AFF'),aliveInk=H('#C48AFF'),nyInk=AMBER,fault=H('#FF6B6B'),light=False)
P['sticker']=dict(ground=H('#D3E8FF'),well=H('#F6FAFF'),ink=H('#1A1033'),sec=H('#473C6B'),dim=H('#6F7AAE'),dimText=H('#5A507F'),deep=H('#A9BCDD'),aliveFill=H('#FF3DAE'),aliveInk=H('#8C107B'),nyInk=H('#6E4400'),fault=H('#98151A'),light=True)
def b(r,g,bb): return (r/255,g/255,bb/255)
NIGHT_RAW=dict(planMode=b(72,150,140),acceptEdits=b(175,135,255),bypass=b(255,107,128),gitBranch=b(137,220,235),pullRequest=b(94,233,181),bubbleLink=b(155,240,255),green=(0.4,0.75,0.45),chipWarm=(0.95,0.38,0.48),chipBlue=(0.41,0.69,1.0),chipScript=(0.78,0.90,0.38),chipGreen=(0.37,0.8,0.44),chipCyan=(0.34,0.82,0.84))
DAY_RAW=dict(planMode=(0.12,0.48,0.44),acceptEdits=(0.43,0.26,0.76),bypass=(0.72,0.16,0.28),gitBranch=(0.12,0.45,0.56),pullRequest=(0.10,0.48,0.33),bubbleLink=H('#0B6572'),green=(0.15,0.47,0.22),chipWarm=(0.72,0.18,0.28),chipBlue=(0.18,0.38,0.78),chipScript=(0.34,0.46,0.08),chipGreen=(0.15,0.47,0.22),chipCyan=(0.10,0.45,0.52))
def tune(raw,p,tint,share):
    out={}
    for k,t in raw.items():
        if t=='sec': out[k]=p['sec']; continue
        m=mix(t,tint,share) if tint else t
        out[k]=readable(m,p['ground'],p['well'])
    return out
NIGHT_T=tune(NIGHT_RAW,P['night'],None,0)
def tones(id):
    p=P[id]
    if id=='night': return NIGHT_T
    if id=='daylight': return tune(DAY_RAW,p,None,0)
    if p['light']: return tune(DAY_RAW,p,p['ink'],0.14)
    raw=dict(NIGHT_T)
    if id in('minimal-mono','phosphor'): raw.update(planMode='sec',gitBranch='sec',pullRequest='sec')
    if id=='lab': raw.update(gitBranch='sec')
    if id=='phosphor':
        t=tune(NIGHT_T,p,p['ink'],0.14); t.update(planMode=p['sec'],gitBranch=p['sec'],pullRequest=p['sec']); return t
    return tune(raw,p,p['ink'],0.14)
def ic_sec(p,icw):
    # promoted(inkSecondary,start 0.6,min 7)
    def promoted(frm,start,minimum):
        t=start; c=mix(frm,p['ink'],t)
        while t<1 and min(cr(c,p['ground']),cr(c,icw))<minimum:
            t+=0.05; c=mix(frm,p['ink'],t)
        return c
    return promoted(p['sec'],0.6,7), promoted(p['dimText'],0.5,4.5)
if __name__=='__main__':
    for id,p in P.items():
        g,w=p['ground'],p['well']; icw=ic_well(g,w,p['ink'])
        print(f"== {id} ICwell {hx(icw)}")
        for n,k in [('aliveInk','aliveInk'),('needsYouInk','nyInk'),('fault','fault')]:
            c=p[k]; now=cr(c,icw); fx=readable(c,g,icw)
            flag='' if now>=4.5 else f"  -> {hx(fx)} g {cr(fx,g):.2f} ICw {cr(fx,icw):.2f} hue {hs(fx)[0]:.1f} dE {de00(c,fx):.1f}"
            print(f"   {n:12s}{hx(c)} ICw {now:.2f}{flag}")
        print(f"   autoMode(base sec) {hx(p['sec'])} ICw {cr(p['sec'],icw):.2f}")
        bad=[]
        for k,c in tones(id).items():
            r=cr(c,icw)
            if r<4.5:
                fx=readable(c,g,icw); bad.append(f"{k} {hx(c)} {r:.2f}->{hx(fx)} {cr(fx,icw):.2f}")
        print("   tones under 4.5 on ICwell:", len(bad), '; '.join(bad))
