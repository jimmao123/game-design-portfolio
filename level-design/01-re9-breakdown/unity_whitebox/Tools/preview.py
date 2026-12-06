import json,sys,matplotlib
matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.rcParams['font.family']=['WenQuanYi Zen Hei','Noto Sans CJK SC','DejaVu Sans']
d=json.load(open(sys.argv[1]))
fig,axs=plt.subplots(2,2,figsize=(22,15))
col={'none':'#4caf50','oneway':'#ffffff','quartz':'#ffd700','keycard_west':'#2196f3','keycard_east':'#ff9800','wrist1':'#00bcd4','wrist2':'#8bc34a','wrist3':'#9c27b0','jointplug':'#f44336','key':'#e91e63','elevator':'k','ladder':'k'}
for ax,f in zip(axs.flat,['B1','1F','2F','3F']):
    for r in d['rooms']:
        if r['floor']!=f: continue
        for m in r['floorMeshes']:
            v=m['verts']
            for i in range(0,len(m['tris']),3):
                t=[v[j] for j in m['tris'][i:i+3]]
                ax.fill([p[0] for p in t],[p[1] for p in t],color={'hub':'#f3c242','stairs':'#8fb8e8','corridor':'#ddd','save':'#8fd18f','outdoor':'#cde','room':'#f3efe6'}[r['cat']],lw=0)
        ax.text(*r['labelPos'],r['zh'],fontsize=6,ha='center')
    for w in d['walls']:
        if w['floor']!=f: continue
        ax.plot([w['a'][0],w['b'][0]],[w['a'][1],w['b'][1]],color={'wall':'#333','railing':'#c00','tall':'#00c','outdoor':'#888'}[w['kind']],lw=1.2)
    for dr in d['doors']:
        if dr['floor']!=f: continue
        c=dr['center'];u=dr['dir'];h=dr['width']/2
        ax.plot([c[0]-u[0]*h,c[0]+u[0]*h],[c[1]-u[1]*h,c[1]+u[1]*h],color=col[dr['lockCat']],lw=4,solid_capstyle='butt',zorder=5)
    for s in d['stairs']:
        if s['from']!=f: continue
        ax.annotate('',xy=s['end'],xytext=s['start'],arrowprops=dict(arrowstyle='->',color='m',lw=2))
    for m in d['markers']:
        if m['floor']==f: ax.plot(*m['pos'],'k*',ms=8)
    ax.set_title(f);ax.set_aspect('equal');ax.grid(alpha=.2)
plt.tight_layout();plt.savefig(sys.argv[2],dpi=70)
