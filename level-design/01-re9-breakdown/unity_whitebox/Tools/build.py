import json, csv, math, sys
import numpy as np
from shapely.geometry import Polygon, LineString, Point, MultiPolygon, box
from shapely.ops import unary_union, linemerge, snap
from shapely import affinity
import mapbox_earcut as earcut

import os
SRC=os.environ.get('RE9_SRC', os.path.join(os.path.dirname(os.path.abspath(__file__)),'src'))+'/'
OUT=sys.argv[1] if len(sys.argv)>1 else 'care_center_whitebox.json'
D=json.load(open(SRC+'care_center_layout.json'))
F=D['floors']
OVR=json.load(open('overrides.json')) if __import__('os').path.exists('overrides.json') else {}

def raw(f,r):
    s=F[f]['m_per_px_est']; return [(x*s,-y*s) for x,y in F[f]['rooms'][r]['poly_px']]

# ---------- floor alignment ----------
def apply(T,pts): return [(T[0]*x+T[1], T[2]*y+T[3]) for x,y in pts]
TF={'1F':(1,0,1,0),'2F':(1.101,19.15,1.095,-6.73)}
def cen(pts): return Polygon(pts).centroid
# 3F: uniform scale + translation from 2 anchors (3F NW Stairway->2F NW Stairway, 3F Attic Storage->2F Chairman's Office)
a1=cen(raw('3F','North West Stairway')); b1=cen(apply(TF['2F'],raw('2F','North West Stairway')))
a2=cen(raw('3F','Attic Storage')); b2=cen(apply(TF['2F'],raw('2F',"Chairman's Office")))
s3=math.hypot(b2.x-b1.x,b2.y-b1.y)/math.hypot(a2.x-a1.x,a2.y-a1.y)
TF['3F']=(s3,b1.x-s3*a1.x,s3,b1.y-s3*a1.y)
sB=1.09
a=cen(raw('B1','Elevator Passage')); b=cen(raw('1F','Elevator Corridor'))
TF['B1']=(sB,b.x-sB*a.x,sB,b.y-sB*a.y)
for k,v in OVR.get('floor_transform',{}).items(): TF[k]=tuple(v)
print('3F scale',round(s3,3),'TF',TF,file=sys.stderr)

FLOOR_ORDER=['B1','1F','2F','3F']; LEVEL={'B1':-1,'1F':0,'2F':1,'3F':2}

def category(f,name,zh):
    n=name.lower()
    if name=='Central Hall': return 'hub'
    if 'stair' in n or 'elevator' in n or 'landing' in n: return 'stairs'
    if 'corridor' in n or 'hallway' in n or 'passage' in n or 'lobby' in n or 'entry' in n: return 'corridor'
    if name in ('Guard Office','Room 201',"Custodian's Office",'Security Room',"Lead Researcher's Office Lounge"): return 'save'
    if name=='Courtyard': return 'outdoor'
    return 'room'

rooms={}  # (floor,name)->dict
for f in FLOOR_ORDER:
    for r,v in F[f]['rooms'].items():
        p=Polygon(apply(TF[f],raw(f,r))).buffer(0)
        if not p.is_valid or p.geom_type!='Polygon': p=max(p.geoms,key=lambda g:g.area) if hasattr(p,'geoms') else p
        p=Polygon([(round(x,2),round(y,2)) for x,y in p.exterior.coords])
        rooms[(f,r)]={'floor':f,'name':r,'zh':v['zh'],'poly':p,'cat':category(f,r,v['zh'])}

# snap rooms on each floor to close tracing gaps
SNAP=0.45
for f in FLOOR_ORDER:
    keys=[k for k in rooms if k[0]==f]
    for it in range(2):
        for k in keys:
            others=unary_union([rooms[o]['poly'].exterior for o in keys if o!=k])
            p=snap(rooms[k]['poly'],others,SNAP).buffer(0)
            if p.geom_type!='Polygon': p=max(p.geoms,key=lambda g:g.area)
            rooms[k]['poly']=p

# ---------- connections ----------
conns=list(csv.DictReader(open(SRC+'connections.csv',encoding='utf-8-sig')))
def lockcat(l):
    if not l: return 'none'
    if '单向' in l: return 'oneway'
    if '石英' in l: return 'quartz'
    if '西翼' in l: return 'keycard_west'
    if '东翼' in l: return 'keycard_east'
    if 'Lv1' in l: return 'wrist1'
    if 'Lv2' in l: return 'wrist2'
    if 'Lv3' in l: return 'wrist3'
    if '插件' in l: return 'jointplug'
    if '电梯' in l: return 'elevator'
    if '梯子' in l: return 'ladder'
    return 'key'

pairs=[]; vertical=[]
for c in conns:
    fa,ra,fb,rb=c['from_floor'],c['from_room'],c['to_floor'],c['to_room']
    lc=lockcat(c['lock'])
    if fa==fb:
        pairs.append((fa,ra,rb,c['lock'],lc,f"{ra} -> {rb}"))
    else:
        vertical.append(c)
        if lc in ('elevator','ladder'): continue
        # stairs: door on upper floor between same-named room (stairwell/hall) and target
        if (fb,ra) in rooms and ra!=rb:
            pairs.append((fb,ra,rb,c['lock'],lc,f"{fa}:{ra} -> {fb}:{rb}"))
        elif (fb,ra) not in rooms:
            print('WARN vertical no upper room',c,file=sys.stderr)

# ---------- walls ----------
def segs_of(p):
    cs=list(p.exterior.coords)
    return [(cs[i],cs[i+1]) for i in range(len(cs)-1)]

def unit(a,b):
    dx,dy=b[0]-a[0],b[1]-a[1]; L=math.hypot(dx,dy); return (dx/L,dy/L),L

walls=[]  # dict floor,a,b,rooms
for f in FLOOR_ORDER:
    keys=[k for k in rooms if k[0]==f]
    lines=unary_union([LineString(rooms[k]['poly'].exterior.coords) for k in keys])
    lines=linemerge(lines) if lines.geom_type!='LineString' else lines
    geoms=lines.geoms if hasattr(lines,'geoms') else [lines]
    for g in geoms:
        cs=list(g.coords)
        for i in range(len(cs)-1):
            a,b=cs[i],cs[i+1]
            if math.hypot(b[0]-a[0],b[1]-a[1])<0.05: continue
            m=Point((a[0]+b[0])/2,(a[1]+b[1])/2)
            adj=[k[1] for k in keys if rooms[k]['poly'].exterior.distance(m)<0.06]
            walls.append({'floor':f,'a':list(a),'b':list(b),'rooms':adj})

# merge collinear consecutive pieces with same adjacency (keeps file small)
def merge_walls(ws):
    out=[]
    from collections import defaultdict
    byk=defaultdict(list)
    for w in ws: byk[(w['floor'],tuple(sorted(w['rooms'])))].append(w)
    for k,lst in byk.items():
        changed=True
        while changed:
            changed=False
            for i in range(len(lst)):
                for j in range(len(lst)):
                    if i==j: continue
                    A,B=lst[i],lst[j]
                    if np.allclose(A['b'],B['a'],atol=1e-6):
                        u1,_=unit(A['a'],A['b']);u2,_=unit(B['a'],B['b'])
                        if abs(u1[0]*u2[1]-u1[1]*u2[0])<1e-3 and u1[0]*u2[0]+u1[1]*u2[1]>0:
                            A['b']=B['b']; lst.pop(j); changed=True; break
                if changed: break
        out+=lst
    return out
walls=merge_walls(walls)

# ---------- doors ----------
DOOR_W=1.2; DOUBLE_W=2.0
doors=[]; problems=[]
def proj(w,p):
    (u,L)=unit(w['a'],w['b']); return (p[0]-w['a'][0])*u[0]+(p[1]-w['a'][1])*u[1]
for (f,ra,rb,lock,lc,label) in pairs:
    if (f,ra) not in rooms or (f,rb) not in rooms:
        problems.append(('missing room',f,ra,rb)); continue
    key=f"{f}|{ra}|{rb}"
    cand=[w for w in walls if w['floor']==f and set([ra,rb])<=set(w['rooms'])]
    big = lc=='quartz' or (rooms[(f,ra)]['cat'] in('hub','corridor','stairs') and rooms[(f,rb)]['cat'] in('hub','corridor','stairs'))
    width=DOUBLE_W if big else DOOR_W
    ov=OVR.get('doors',{}).get(key,{})
    width=ov.get('width',width)
    if not cand:
        # not adjacent: put door on ra's wall nearest to rb, and log
        pa,pb=rooms[(f,ra)]['poly'],rooms[(f,rb)]['poly']
        problems.append(('not adjacent',f,ra,rb,round(pa.distance(pb),2)))
        continue
    w=max(cand,key=lambda w:unit(w['a'],w['b'])[1])
    (u,L)=unit(w['a'],w['b'])
    t=ov.get('t',0.5)  # fraction along wall
    if 'center' in ov:
        cc=ov['center']; u=tuple(ov.get('dir',u)); ul=math.hypot(*u); u=(u[0]/ul,u[1]/ul)
        doors.append({'floor':f,'rooms':[ra,rb],'lock':lock,'lockCat':lc,'width':round(width,2),'center':list(cc),'dir':[u[0],u[1]],'key':key,'label':label,'_w':None,'_c':0})
        continue
    if L<width+0.2:
        # shared wall too short (rooms traced with a gap or only touching at a corner):
        # place the door on the band where both rooms come within 0.5 m of each other
        pa,pb=rooms[(f,ra)]['poly'],rooms[(f,rb)]['poly']
        z=pa.buffer(0.5,join_style=2).intersection(pb.buffer(0.5,join_style=2))
        if not z.is_empty and z.area>0.05:
            if z.geom_type!='Polygon': z=max(z.geoms,key=lambda g:g.area)
            cs,e0,e1=obb(z) if 'obb' in globals() else (None,None,None)
            r=z.minimum_rotated_rectangle; rc=list(r.exterior.coords)[:4]
            e0=(rc[1][0]-rc[0][0],rc[1][1]-rc[0][1]); e1=(rc[2][0]-rc[1][0],rc[2][1]-rc[1][1])
            le=e0 if math.hypot(*e0)>=math.hypot(*e1) else e1; ll=math.hypot(*le)
            if ll>=0.9:
                cz=z.centroid; uu=(le[0]/ll,le[1]/ll)
                width=min(width,max(0.9,ll-0.3))
                doors.append({'floor':f,'rooms':[ra,rb],'lock':lock,'lockCat':lc,'width':round(width,2),'center':[cz.x,cz.y],'dir':[uu[0],uu[1]],'key':key,'label':label,'_w':None,'_c':0,'_band':True})
                continue
        width=max(0.8,L-0.2)
    c=t*L; c=min(max(c,width/2+0.1),L-width/2-0.1)
    doors.append({'floor':f,'rooms':[ra,rb],'lock':lock,'lockCat':lc,'width':round(width,2),
                  'center':[w['a'][0]+u[0]*c,w['a'][1]+u[1]*c],'dir':[u[0],u[1]],'key':key,'label':label,'_w':w,'_c':c})

# cut door gaps from walls
for d in doors:
    w=d['_w']
    if w is None: continue
    (u,L)=unit(w['a'],w['b']); c=d['_c']; h=d['width']/2
    pieces=[]
    if c-h>0.05: pieces.append((0,c-h))
    if L-(c+h)>0.05: pieces.append((c+h,L))
    w['_cut']=w.get('_cut',[])+[(c-h,c+h)]
final=[]
for w in walls:
    (u,L)=unit(w['a'],w['b'])
    cuts=sorted(w.get('_cut',[]))
    s=0
    for (x0,x1) in cuts+[(L,L)]:
        if x0-s>0.05:
            final.append({'floor':w['floor'],'a':[w['a'][0]+u[0]*s,w['a'][1]+u[1]*s],'b':[w['a'][0]+u[0]*x0,w['a'][1]+u[1]*x0],'rooms':w['rooms']})
        s=max(s,x1)
walls=final
# second pass: every wall piece roughly parallel to a door (duplicate / offset walls from tracing gaps) or tiny
# connector pieces inside the door box are cut too, so every door is a real opening
door_boxes={}
for d in doors:
    c=d['center']; u=d['dir']; h=d['width']/2; n=(-u[1],u[0]); dep=0.65 if d.get('_band') else 0.45
    pts=[(c[0]+u[0]*h*sx+n[0]*dep*sy, c[1]+u[1]*h*sx+n[1]*dep*sy) for sx,sy in ((-1,-1),(1,-1),(1,1),(-1,1))]
    door_boxes.setdefault(d['floor'],[]).append((Polygon(pts),u))
final=[]
for w in walls:
    seg=LineString([w['a'],w['b']]); (uw,Lw)=unit(w['a'],w['b']); geom=seg
    for (bx,u) in door_boxes.get(w['floor'],[]):
        if not geom.intersects(bx): continue
        par=abs(uw[0]*u[0]+uw[1]*u[1])>0.9
        if par or Lw<0.6: geom=geom.difference(bx)
    parts=[geom] if geom.geom_type=='LineString' else [g for g in getattr(geom,'geoms',[]) if g.geom_type=='LineString']
    for g in parts:
        cs=list(g.coords)
        if len(cs)>=2 and g.length>0.05:
            final.append(dict(w,a=list(cs[0]),b=list(cs[-1])))
walls=final
for d in doors: d.pop('_w'); d.pop('_c'); d.pop('_band',None)

# wall kinds: railing on upper floors facing 1F Central Hall void; tall on 1F hall under void
hall1=rooms[('1F','Central Hall')]['poly']
hall2=rooms[('2F','Central Hall')]['poly']
cover2=unary_union([rooms[k]['poly'] for k in rooms if k[0]=='2F'])
void=hall2.convex_hull.difference(cover2.buffer(0.05))
void=max(void.geoms,key=lambda g:g.area) if hasattr(void,'geoms') else void
void=void.buffer(-0.02)
VOID=void
for w in walls:
    (u,L)=unit(w['a'],w['b']); m=((w['a'][0]+w['b'][0])/2,(w['a'][1]+w['b'][1])/2)
    n=(-u[1],u[0])
    pL=Point(m[0]+n[0]*0.6,m[1]+n[1]*0.6); pR=Point(m[0]-n[0]*0.6,m[1]-n[1]*0.6)
    kind='wall'
    if w['floor']=='2F' and len(w['rooms'])==1 and (void.contains(pL) or void.contains(pR)): kind='railing'
    if w['floor']=='1F' and 'Central Hall' in w['rooms'] and (void.contains(pL) or void.contains(pR)): kind='tall'
    if w['rooms']==['Courtyard']: kind='outdoor'
    w['kind']=kind
    w['a']=[round(v,3) for v in w['a']]; w['b']=[round(v,3) for v in w['b']]
for d in doors: d['center']=[round(v,3) for v in d['center']]; d['dir']=[round(v,4) for v in d['dir']]

# ---------- stairs ----------
STAIR_PAIRS=[('1F','North West Stairway','2F','North West Stairway'),
             ('2F','North West Stairway','3F','North West Stairway'),
             ('1F','South West Stairway','2F','South West Stairway'),
             ('1F','East Stairway','2F','East Stairway'),
             ('1F','South East Stairway','2F','South East Stairway')]
stairs=[]
def obb(p):
    r=p.minimum_rotated_rectangle; cs=list(r.exterior.coords)[:4]
    e0=(cs[1][0]-cs[0][0],cs[1][1]-cs[0][1]); e1=(cs[2][0]-cs[1][0],cs[2][1]-cs[1][1])
    return cs,e0,e1
RUN_PER_STOREY=7.0
for (fl,rl,fu,ru) in STAIR_PAIRS:
    lo=rooms[(fl,rl)]['poly']; up=rooms[(fu,ru)]['poly']
    ov=OVR.get('stairs',{}).get(f"{fl}|{rl}")
    inter=lo.intersection(up)
    base=inter if inter.area>12 else lo
    if base.geom_type!='Polygon': base=max(base.geoms,key=lambda g:g.area)
    # largest axis-aligned-ish inner rect approximation: erode until it fits
    core=base
    cs,e0,e1=obb(core)
    L0,L1=math.hypot(*e0),math.hypot(*e1)
    long_e,short_e=(e0,e1) if L0>=L1 else (e1,e0)
    Ll,Ls=max(L0,L1),min(L0,L1)
    c=core.centroid
    ul=(long_e[0]/Ll,long_e[1]/Ll)
    width=min(1.8,max(1.0,Ls-0.4))
    if ov:
        stairs.append({'from':fl,'to':fu,'name':rl,'start':ov['start'],'end':ov['end'],'width':ov.get('width',width),'uturn':ov.get('uturn',False),'note':'override'}); continue
    run=min(Ll-0.6,RUN_PER_STOREY)
    uturn = Ll-0.6 < RUN_PER_STOREY*0.75 and Ls>=2.6
    if uturn: run=min(Ll-0.6,RUN_PER_STOREY/2+1.2)
    # direction: end nearer to upper room's centroid
    pA=(c.x-ul[0]*run/2,c.y-ul[1]*run/2); pB=(c.x+ul[0]*run/2,c.y+ul[1]*run/2)
    uc=up.centroid
    if math.hypot(pA[0]-uc.x,pA[1]-uc.y)<math.hypot(pB[0]-uc.x,pB[1]-uc.y): pA,pB=pB,pA
    if uturn: width=min(1.6,(Ls-0.3)/2)
    stairs.append({'from':fl,'to':fu,'name':rl,'start':[round(pA[0],2),round(pA[1],2)],'end':[round(pB[0],2),round(pB[1],2)],
                   'width':round(width,2),'uturn':uturn,'note':'auto: in overlap of both stairwells' if inter.area>12 else 'auto: lower stairwell only (floors misaligned)'})

# Central Hall grand stair (to be calibrated from video): two flights along west/east inside the 1F hall rising north to 2F gallery
gs=OVR.get('grand_stair')
if gs:
    for s in gs: stairs.append(dict(s,**{'from':'1F','to':'2F','name':'Central Hall Grand Stair','note':'override'}))
else:
    # guess: twin flights along the west/east sides of the double-height void, rising south to the U gallery base
    vminx,vminy,vmaxx,vmaxy=VOID.bounds
    base_y=hall2.intersection(box(vminx,vminy-6,vmaxx,vmaxy)).bounds[1]
    for side,x in (('W',vminx+1.1),('E',vmaxx-1.1)):
        top=[round(x,2),round(vminy+0.05,2)]
        stairs.append({'from':'1F','to':'2F','name':'Central Hall Grand Stair '+side,'start':[top[0],round(top[1]+RUN_PER_STOREY,2)],'end':top,'width':2.0,'uturn':False,'note':'guess: calibrate with video'})

# ---------- markers ----------
markers=[]
def cpt(f,r): p=rooms[(f,r)]['poly'].representative_point(); return [round(p.x,2),round(p.y,2)]
markers.append({'type':'elevator','floor':'1F','pos':cpt('1F','Elevator Corridor'),'label':'电梯 → B1','toFloor':'B1'})
markers.append({'type':'elevator','floor':'B1','pos':cpt('B1','Elevator Passage'),'label':'电梯 → 1F','toFloor':'1F'})
markers.append({'type':'elevator','floor':'3F','pos':cpt('3F','Elevator Passage'),'label':'维克多电梯','toFloor':''})
markers.append({'type':'ladder','floor':'2F','pos':cpt('2F',"Chairman's Office"),'label':'梯子 ↑ 3F 阁楼储藏间','toFloor':'3F'})
for k,v in rooms.items():
    if v['cat']=='save': markers.append({'type':'save','floor':k[0],'pos':cpt(*k),'label':'存档/物品箱','toFloor':''})
_cols=[]
for x,y in list(VOID.simplify(0.3).exterior.coords)[:-1]:
    if any(math.hypot(x-a,y-b)<2.0 for a,b in _cols): continue
    _cols.append((x,y))
for x,y in _cols:
    markers.append({'type':'column','floor':'1F','pos':[round(x,2),round(y,2)],'label':'','toFloor':'2F'})
markers.append({'type':'spawn','floor':'2F','pos':cpt('2F','Room 203'),'label':'Grace 起点','toFloor':''})

# ---------- floor slabs: partition of closed union ----------
def tri(poly):
    rings=[list(poly.exterior.coords)[:-1]]+[list(i.coords)[:-1] for i in poly.interiors]
    verts=np.array([p for r in rings for p in r],dtype=np.float64)
    ends=np.cumsum([len(r) for r in rings]).astype(np.uint32)
    t=earcut.triangulate_float64(verts,ends)
    return verts.round(3).tolist(), t.astype(int).tolist(), [int(e) for e in ends]

stair_holes={}
stair_up_l={}
for s in stairs:
    a,b=s['start'],s['end']; w=s['width']*(2.05 if s['uturn'] else 1)
    ls=LineString([a,b])
    fp=ls.buffer(w/2,cap_style=2)
    if s['uturn']:
        # u-turn: both flights side by side, hole over whole footprint except landing
        pass
    stair_holes.setdefault(s['to'],[]).append(fp)
    stair_up_l.setdefault(s['from'],[]).append(fp)
stair_up={k:unary_union(v) for k,v in stair_up_l.items()}

room_out=[]
for f in FLOOR_ORDER:
    keys=[k for k in rooms if k[0]==f]
    allp=unary_union([rooms[k]['poly'] for k in keys])
    closed=allp.buffer(0.35,join_style=2).buffer(-0.35,join_style=2)
    holes=unary_union(stair_holes.get(f,[])) if stair_holes.get(f) else None
    used=None
    for k in sorted(keys,key=lambda k:-rooms[k]['poly'].area):
        p=rooms[k]['poly'].buffer(0.3,join_style=2).intersection(closed)
        if used is not None: p=p.difference(used)
        used=p if used is None else used.union(p)
        ceil=p
        if holes is not None: p=p.difference(holes)
        def meshes_of(p):
            parts=[g for g in (p.geoms if hasattr(p,'geoms') else [p]) if g.geom_type=='Polygon' and g.area>0.05]
            out=[]
            for g in parts:
                g=g.simplify(0.01)
                v,t,e=tri(g); out.append({'verts':v,'tris':t,'ringEnds':e})
            return out
        meshes=meshes_of(p)
        # ceiling: own footprint minus stairs rising from this floor; open above the double-height hall and outdoors
        if k==('2F','Central Hall'): ceil=ceil.union(VOID.buffer(0.05))
        if stair_up.get(f) is not None: ceil=ceil.difference(stair_up[f])
        ceil_meshes=[] if (k==('1F','Central Hall') or rooms[k]['cat']=='outdoor') else meshes_of(ceil)
        v=rooms[k]
        pc=v['poly'].representative_point()
        room_out.append({'floor':f,'name':k[1],'zh':v['zh'],'cat':v['cat'],'labelPos':[round(pc.x,2),round(pc.y,2)],
                         'outline':[[round(x,3),round(y,3)] for x,y in list(v['poly'].exterior.coords)[:-1]],'floorMeshes':meshes,'ceilingMeshes':ceil_meshes,
                         'area':round(v['poly'].area,1)})

out={'version':1,'units':'meters; x=east, y(z in Unity)=north',
     'floors':[{'id':f,'level':LEVEL[f],'transform':TF[f]} for f in FLOOR_ORDER],
     'rooms':room_out,'walls':walls,'doors':doors,'stairs':stairs,'markers':markers,
     'problems':[list(map(str,p)) for p in problems]}
json.dump(out,open(OUT,'w'),ensure_ascii=False,separators=(',',':'))
print('rooms',len(room_out),'walls',len(walls),'doors',len(doors),'stairs',len(stairs),file=sys.stderr)
for p in problems: print('PROBLEM',p,file=sys.stderr)
for s in stairs: print('STAIR',s['name'],s['from'],s['note'],s['uturn'],file=sys.stderr)
