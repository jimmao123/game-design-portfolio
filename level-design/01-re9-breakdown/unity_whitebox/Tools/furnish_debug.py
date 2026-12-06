# top-down debug plot of furnish output:  python furnish_debug.py <furnished.json> <floor> <out.png> [x0 z0 x1 z1]
import json, sys, math
from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import box
from shapely import affinity
D = json.load(open(sys.argv[1], encoding='utf-8')); fl = sys.argv[2]
xs=[];zs=[]
for r in D['rooms']:
    if r['floor']==fl: xs+=r['outline'][0::2]; zs+=r['outline'][1::2]
x0,z0,x1,z1 = (min(xs)-1,min(zs)-1,max(xs)+1,max(zs)+1) if len(sys.argv)<5 else map(float,sys.argv[4:8])
S=14; W=int((x1-x0)*S); H=int((z1-z0)*S)
im=Image.new('RGB',(W,H),(25,25,28)); d=ImageDraw.Draw(im)
P=lambda x,z:((x-x0)*S,(z1-z)*S)
f=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',12)
for r in D['rooms']:
    if r['floor']!=fl: continue
    o=r['outline']; d.polygon([P(o[i],o[i+1]) for i in range(0,len(o),2)],fill=(55,58,68),outline=(120,120,130))
for w in D['walls']:
    if w['floor']==fl: d.line([P(*w['a']),P(*w['b'])],fill=(230,140,70),width=3)
for p in D.get('props',[]):
    if p['floor']!=fl: continue
    b=affinity.translate(affinity.rotate(box(-p['size'][0]/2,-p['size'][1]/2,p['size'][0]/2,p['size'][1]/2),-p['yaw'],origin=(0,0)),*p['pos'])
    d.polygon([P(*c) for c in list(b.exterior.coords)],fill=(150,150,110),outline=(230,230,180))
for dd in D['doors']:
    if dd['floor']!=fl: continue
    c=dd['center'];u=dd['dir'];h=dd['width']/2
    d.line([P(c[0]-u[0]*h,c[1]-u[1]*h),P(c[0]+u[0]*h,c[1]+u[1]*h)],fill=(80,220,80) if dd['lockCat']=='none' else (240,60,200),width=5)
for l in D.get('lights',[]):
    if l['floor']!=fl: continue
    x,z=l['pos'][0],l['pos'][2]; c=tuple(int(255*v) for v in l['color']); d.ellipse([P(x,z)[0]-5,P(x,z)[1]-5,P(x,z)[0]+5,P(x,z)[1]+5],fill=c)
for a in D.get('actors',[]):
    if a['floor']!=fl: continue
    q=P(*a['pos']); d.ellipse([q[0]-6,q[1]-6,q[0]+6,q[1]+6],fill=(255,40,40)); d.text((q[0]+7,q[1]-7),a['label'],font=f,fill=(255,120,120))
for r in D['rooms']:
    if r['floor']==fl: d.text(P(*r['labelPos']),r['zh'],font=f,fill=(140,200,255))
im.save(sys.argv[3])
