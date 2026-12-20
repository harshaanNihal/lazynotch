import sys; sys.path.insert(0,'/tmp/themes3-auditor')
from cm import *
n=P['neo-mirai']; g,w=n['ground'],n['well']
ACC={'gold':H('#D4AF37'),'lime':H('#e9f7a1'),'mint':H('#9df2c6'),'glacier':H('#8fbeff'),'lilac':H('#d8b8ff'),'orchid':H('#f5b0ec')}
inks={k:n[k] for k in('ink','sec','dimText','nyInk','fault')}
for lvl in (0.04,0.05,0.06,0.07,0.08):
    row=[]
    for a,c in ACC.items():
        bg=mix(g,c,lvl); ii=dict(inks); ii['alive']=c
        k=min(ii,key=lambda k:cr(ii[k],bg))
        row.append(f"{a} {hx(bg)} {cr(bg,g):.3f} worst {cr(ii[k],bg):.2f}({k})")
    print(lvl,' | '.join(row))
print('well vs sun(gold .06):',cr(w,mix(g,ACC['gold'],0.06)), ' .05:',cr(w,mix(g,ACC['gold'],0.05)))
print('needs 4.5: max bg contrast over ground =',cr(n['dimText'],g)/4.5)
