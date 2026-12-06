# Debug: overlay doors + room labels on walkability grid  (python grid_debug.py 2F)
import json, sys
from PIL import Image, ImageDraw, ImageFont
fl = sys.argv[1]; S = 4
d = json.load(open('Assets/RE9Whitebox/Data/care_center_whitebox.json', encoding='utf-8'))
xs=[];zs=[]
for r in d['rooms']:
    if r['floor']==fl: xs+=r['outline'][0::2]; zs+=r['outline'][1::2]
x0=min(xs)-1; z0=min(zs)-1; C=0.2
im=Image.open(f'WalkthroughOut/grid_{fl}.png').convert('RGB')
W,H=im.size; im=im.resize((W*S,H*S),Image.NEAREST); dr=ImageDraw.Draw(im)
def px(x,z): return ((x-x0)/C*S, H*S-(z-z0)/C*S)
f=ImageFont.truetype('Assets/RE9Whitebox/Fonts/simhei.ttf',14)
for r in d['rooms']:
    if r['floor']==fl: dr.text(px(*r['labelPos']),r['zh'],fill=(255,0,0),font=f)
for dd in d['doors']:
    if dd['floor']!=fl: continue
    cx,cz=dd['center']; ux,uz=dd['dir']; hw=dd['width']/2
    dr.line([px(cx-ux*hw,cz-uz*hw),px(cx+ux*hw,cz+uz*hw)],fill=(0,200,0),width=3)
for s in d['stairs']:
    if s['from']==fl or s['to']==fl:
        dr.line([px(*s['start']),px(*s['end'])],fill=(255,140,0),width=3)
im.save(f'WalkthroughOut/grid_{fl}_dbg.png')
