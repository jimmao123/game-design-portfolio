import json,sys
d=json.load(open(sys.argv[1]))
def fl(a): return [v for p in a for v in p]
o={'version':d['version'],'floors':[{'id':f['id'],'level':f['level']} for f in d['floors']],'rooms':[],'walls':[],'doors':[],'stairs':[],'markers':[],'problems':[' | '.join(p) for p in d['problems']]}
for r in d['rooms']:
    o['rooms'].append({'floor':r['floor'],'name':r['name'],'zh':r['zh'],'cat':r['cat'],'labelPos':r['labelPos'],'outline':fl(r['outline']),'area':r['area'],
        'meshes':[{'verts':fl(m['verts']),'tris':m['tris'],'ringEnds':m['ringEnds']} for m in r['floorMeshes']],
        'ceilings':[{'verts':fl(m['verts']),'tris':m['tris'],'ringEnds':m['ringEnds']} for m in r['ceilingMeshes']]})
for w in d['walls']: o['walls'].append({'floor':w['floor'],'a':w['a'],'b':w['b'],'kind':w['kind'],'rooms':w['rooms']})
for x in d['doors']: o['doors'].append({k:x[k] for k in ('floor','rooms','lock','lockCat','width','center','dir','key','label')})
for s in d['stairs']: o['stairs'].append({'from':s['from'],'to':s['to'],'name':s['name'],'start':s['start'],'end':s['end'],'width':s['width'],'uturn':s['uturn'],'note':s['note']})
o['markers']=d['markers']
json.dump(o,open(sys.argv[2],'w'),ensure_ascii=False,separators=(',',':'))
