import math, colorsys
def H(h):
    h=h.lstrip('#'); return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
def F(r,g,b): return (r,g,b)
def hx(c): return '#%02X%02X%02X'%tuple(int(round(min(max(x,0),1)*255)) for x in c)
def lin(ch): return ch/12.92 if ch<=0.03928 else ((ch+0.055)/1.055)**2.4
def lum(c): return 0.2126*lin(c[0])+0.7152*lin(c[1])+0.0722*lin(c[2])
def cr(a,b):
    l1,l2=lum(a),lum(b); return (max(l1,l2)+0.05)/(min(l1,l2)+0.05)
def mix(a,b,t): return tuple(a[i]+(b[i]-a[i])*t for i in range(3))
def hs(c):
    h,s,v=colorsys.rgb_to_hsv(*c); return h*360,s
def hued(a,b):
    x,y=hs(a),hs(b)
    if x[1]<0.15 or y[1]<0.15: return None
    d=abs(x[0]-y[0]); return min(d,360-d)
def lightened(c,bgs,t):
    for s in range(101):
        k=s/100; cand=tuple(c[i]+(1-c[i])*k for i in range(3))
        if all(cr(cand,b)>=t for b in bgs): return cand
    return (1,1,1)
def darkened(c,bgs,t):
    for s in range(101):
        f=1-s/100; cand=tuple(x*f for x in c)
        if all(cr(cand,b)>=t for b in bgs): return cand
    return (0,0,0)
def readable(tone,ground,well,target=4.5):
    bgs=[ground,well]
    if all(cr(tone,b)>=target for b in bgs): return tone
    isLight=cr(ground,(0,0,0))>cr(ground,(1,1,1))
    return darkened(tone,bgs,target) if isLight else lightened(tone,bgs,target)
def ic_well(ground,well,ink):
    lift=0.0; w=well
    while cr(w,ground)<1.4 and lift<1:
        lift+=0.02; w=mix(well,ink,lift)
    return w
# Lab / dE00
def lab(c):
    r,g,b=[lin(x) for x in c]
    X=0.4124564*r+0.3575761*g+0.1804375*b; Y=0.2126729*r+0.7151522*g+0.0721750*b; Z=0.0193339*r+0.1191920*g+0.9503041*b
    xn,yn,zn=0.95047,1.0,1.08883
    f=lambda t: t**(1/3) if t>0.008856 else 7.787*t+16/116
    fx,fy,fz=f(X/xn),f(Y/yn),f(Z/zn)
    return 116*fy-16,500*(fx-fy),200*(fy-fz)
def de00(c1,c2):
    L1,a1,b1=lab(c1); L2,a2,b2=lab(c2)
    C1=math.hypot(a1,b1); C2=math.hypot(a2,b2); Cb=(C1+C2)/2
    G=0.5*(1-math.sqrt(Cb**7/(Cb**7+25**7)))
    a1p=(1+G)*a1; a2p=(1+G)*a2
    C1p=math.hypot(a1p,b1); C2p=math.hypot(a2p,b2)
    h1p=math.degrees(math.atan2(b1,a1p))%360; h2p=math.degrees(math.atan2(b2,a2p))%360
    dLp=L2-L1; dCp=C2p-C1p
    dh=h2p-h1p
    if C1p*C2p==0: dh=0
    elif dh>180: dh-=360
    elif dh<-180: dh+=360
    dHp=2*math.sqrt(C1p*C2p)*math.sin(math.radians(dh/2))
    Lbp=(L1+L2)/2; Cbp=(C1p+C2p)/2
    if C1p*C2p==0: hbp=h1p+h2p
    elif abs(h1p-h2p)<=180: hbp=(h1p+h2p)/2
    elif h1p+h2p<360: hbp=(h1p+h2p+360)/2
    else: hbp=(h1p+h2p-360)/2
    T=1-0.17*math.cos(math.radians(hbp-30))+0.24*math.cos(math.radians(2*hbp))+0.32*math.cos(math.radians(3*hbp+6))-0.20*math.cos(math.radians(4*hbp-63))
    dth=30*math.exp(-((hbp-275)/25)**2)
    Rc=2*math.sqrt(Cbp**7/(Cbp**7+25**7))
    Sl=1+0.015*(Lbp-50)**2/math.sqrt(20+(Lbp-50)**2); Sc=1+0.045*Cbp; Sh=1+0.015*Cbp*T
    Rt=-math.sin(math.radians(2*dth))*Rc
    return math.sqrt((dLp/Sl)**2+(dCp/Sc)**2+(dHp/Sh)**2+Rt*(dCp/Sc)*(dHp/Sh))

AMBER=F(1.0,0.706,0.329)
PROV={'claude':F(0.85,0.47,0.34),'codex':F(0.4,0.435,0.945),'devin':F(0.96,0.8,0.26),'antigravity':H('#4fc3d7')}
LIME=F(0.914,0.969,0.631); ORCHID=H('#F5B0EC')
NIGHT_BAND=dict(bandInk=F(0.902,0.910,0.949),bandInkSecondary=F(0.62,0.65,0.78),bandWell=F(0.086,0.110,0.212),bandSlate=F(0.427,0.455,0.6),bandSlateDeep=F(0.227,0.259,0.4),bandFault=F(1,0.3,0.3))
P={}
P['night']=dict(ground=F(0.039,0.051,0.102),well=F(0.086,0.110,0.212),ink=F(0.902,0.910,0.949),sec=F(0.62,0.65,0.78),dim=F(0.427,0.455,0.6),dimText=H('#7E84A5'),deep=F(0.227,0.259,0.4),aliveFill=LIME,aliveInk=LIME,nyInk=AMBER,fault=F(1,0.3,0.3),light=False)
P['daylight']=dict(ground=H('#EEF2F9'),well=H('#DCE3F0'),ink=H('#121A30'),sec=H('#465070'),dim=H('#5F6988'),dimText=H('#5A6481'),deep=H('#AFB8CE'),aliveFill=LIME,aliveInk=F(0.3741,0.4125,0.0404),nyInk=F(0.5478,0.3479,0.0078),fault=F(0.7632,0.1167,0.1451),light=True,band=NIGHT_BAND)
P['minimal-mono']=dict(ground=H('#0F1011'),well=H('#202123'),ink=H('#F1F1F1'),sec=H('#A9A9A9'),dim=H('#6E6E6E'),dimText=H('#888888'),deep=H('#37383B'),aliveFill=LIME,aliveInk=LIME,nyInk=AMBER,fault=F(1,0.3,0.3),light=False)
P['neo-mirai']=dict(ground=H('#1D1F21'),well=H('#232C2B'),ink=H('#FFF6E6'),sec=H('#AA9E8A'),dim=H('#7A7467'),dimText=H('#979184'),deep=H('#45423B'),aliveFill=H('#D4AF37'),aliveInk=H('#D4AF37'),nyInk=AMBER,fault=H('#FF5C8A'),light=False)
P['lab']=dict(ground=H('#16140F'),well=H('#2A261E'),ink=H('#E5DDD2'),sec=H('#A79E90'),dim=H('#7A7266'),dimText=H('#9A9183'),deep=H('#4A443A'),aliveFill=H('#9CC4E4'),aliveInk=H('#9CC4E4'),nyInk=AMBER,fault=H('#EF5C58'),light=False)
P['fern']=dict(ground=H('#131C11'),well=H('#1E2A1B'),ink=H('#F0ECE0'),sec=H('#B4C2AB'),dim=H('#7D8B74'),dimText=H('#95A48B'),deep=H('#3E4C39'),aliveFill=H('#85B57E'),aliveInk=H('#85B57E'),nyInk=AMBER,fault=H('#FF6B6B'),light=False)
P['velvet']=dict(ground=H('#1C111F'),well=H('#2B1D30'),ink=H('#F2E8F3'),sec=H('#BFAEC3'),dim=H('#847689'),dimText=H('#A090A6'),deep=H('#523F58'),aliveFill=ORCHID,aliveInk=ORCHID,nyInk=AMBER,fault=H('#FF6B6B'),light=False)
P['linen']=dict(ground=H('#F4EFE6'),well=H('#E8E0D3'),ink=H('#241A28'),sec=H('#594C5E'),dim=H('#716376'),dimText=H('#6C5E70'),deep=H('#B7ABB9'),aliveFill=ORCHID,aliveInk=H('#8F2480'),nyInk=H('#784B00'),fault=H('#A7191F'),light=True,band=dict(bandInk=H('#F2E8F3'),bandInkSecondary=H('#BFAEC3'),bandWell=H('#2B1D30'),bandSlate=H('#847689'),bandSlateDeep=H('#523F58'),bandFault=H('#FF6B6B')))
BLACK=(0,0,0)
if __name__=='__main__':
    for id,p in P.items():
        g,w=p['ground'],p['well']; icw=ic_well(g,w,p['ink'])
        b=p.get('band') or dict(bandInk=p['ink'],bandInkSecondary=p['sec'],bandWell=w,bandSlate=p['dim'],bandSlateDeep=p['deep'],bandFault=p['fault'])
        print(f"== {id}  ground {hx(g)} well {hx(w)} ({cr(w,g):.2f}) ICwell {hx(icw)} ({cr(icw,g):.2f})  ground/black {cr(g,BLACK):.2f}")
        for n,k in [('ink','ink'),('sec','sec'),('dimText','dimText'),('alive','aliveInk'),('needsYou','nyInk'),('fault','fault')]:
            c=p[k]; print(f"   {n:9s}{hx(c)} g {cr(c,g):5.2f} w {cr(c,w):5.2f} ICw {cr(c,icw):5.2f}  sat {hs(c)[1]:.3f} hue {hs(c)[0]:5.1f}")
        print(f"   shapes: dim {hx(p['dim'])} g {cr(p['dim'],g):.2f} w {cr(p['dim'],w):.2f} | deep {hx(p['deep'])} g {cr(p['deep'],g):.2f} w {cr(p['deep'],w):.2f}")
        print(f"   band: slate {hx(b['bandSlate'])} {cr(b['bandSlate'],BLACK):.2f} | slateDeep {hx(b['bandSlateDeep'])} {cr(b['bandSlateDeep'],BLACK):.2f} | fault {cr(b['bandFault'],BLACK):.2f} | alive {cr(p['aliveFill'],BLACK):.2f} | well {hx(b['bandWell'])} {cr(b['bandWell'],BLACK):.2f}")
        af=p['aliveFill']
        ds=' '.join(f"{n} {hued(af,c):.1f}" if hued(af,c) is not None else f"{n} n/a" for n,c in [('amber',AMBER)]+list(PROV.items())+[('fault',p['fault'])])
        print(f"   alive hue {hs(af)[0]:.1f}: {ds}")
        print(f"   dE00 aliveFill~amber {de00(af,AMBER):.1f} | aliveInk~fault {de00(p['aliveInk'],p['fault']):.1f} | nyInk~fault {de00(p['nyInk'],p['fault']):.1f} | aliveInk~nyInk {de00(p['aliveInk'],p['nyInk']):.1f} | bandFault~amber {de00(b['bandFault'],AMBER):.1f} hue {hued(b['bandFault'],AMBER):.1f} | L-ratio alive/fault {cr(p['aliveInk'],p['fault']):.2f}")
