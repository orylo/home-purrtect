#!/usr/bin/env python3
"""Install 36 redrawn big-shoe/small-driver frames. Originals stay versioned."""
from pathlib import Path
import json
import numpy as np
from PIL import Image,ImageDraw
from install_snake_v3 import extract
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/act1/source/car-v4';DEST=ROOT/'assets/act1/fungus_car/animation-v4'
def install():
    cells=sum([extract(SRC/name) for name in ['drive-brake.png','reverse-breakdown.png','idle-shoot.png']],[])
    scale=min(650/max(c.width for c in cells),340/max(c.height for c in cells))
    DEST.mkdir(parents=True,exist_ok=True)
    sheet=Image.new('RGB',(1152,1620),(232,224,205));d=ImageDraw.Draw(sheet);bounds=[]
    for i,c in enumerate(cells):
        # Keep leather-body center stable when muzzle flash extends the alpha bbox.
        a=np.array(c); yy,xx=np.indices(a.shape[:2]);r,g,b=a[:,:,0],a[:,:,1],a[:,:,2]
        brown=(r>85)&(r<220)&(g>50)&(g<155)&(b<g*.8)&(r>g*1.2)&(a[:,:,3]>120)
        cx=float(xx[brown].mean()) if brown.any() else c.width*.5
        c=c.resize((round(c.width*scale),round(c.height*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(768,512));canvas.alpha_composite(c,(round(384-cx*scale),480-c.height));canvas.save(DEST/f'{i}.png')
        bounds.append(canvas.getchannel('A').point(lambda x:255 if x>120 else 0).getbbox())
        xy=(i%3*384,i//3*135);thumb=canvas.resize((192,128));sheet.paste(thumb,xy,thumb);d.text((xy[0]+200,xy[1]+70),f'{i} / {i%6}',fill='black')
    sheet.save(SRC/'contact-sheet.jpg')
    def seq(n):return list(range(n,n+6))
    anims={'idle':(seq(24),6,True),'walk':(seq(0),10,True),'drive':(seq(0),10,True),'attack':(seq(0),8,False),'brake':(seq(6),6,False),'reverse':(seq(12),6,False),'breakdown':(seq(18),6,True),'recover':(seq(18),6,True),'shoot':(seq(30),8,False),'warn':([0,1],4,True),'hit':([21],8,False),'enrage':([18],8,False)}
    lines=['[gd_resource type="SpriteFrames" load_steps=37 format=3]']
    lines += [f'[ext_resource type="Texture2D" path="res://assets/act1/fungus_car/animation-v4/{i}.png" id="f{i}"]' for i in range(36)]
    entries=[]
    for name,(seq,fps,loop) in anims.items():
        frames=','.join('{"duration":1.0,"texture":ExtResource("f%d")}'%i for i in seq)
        entries.append('{"frames":[%s],"loop":%s,"name":&"%s","speed":%s}'%(frames,str(loop).lower(),name,fps))
    (ROOT/'assets/act1/fungus_car/fungus_car_frames.tres').write_text('\n'.join(lines+['[resource]','animations = ['+',\n'.join(entries)+']']))
    data={'unique_new_drawings':36,'canvas':[768,512],'foot_y':480,'scale':scale,'anchor':'leather body centroid','alpha_bounds':bounds,'animations':anims}
    (SRC/'manifest.json').write_text(json.dumps(data,indent=2))
    p=ROOT/'assets/act1/animation_manifest.json';m=json.loads(p.read_text());m['fungus_car']={'revision':'car-v4-big-shoe','new_unique_drawings':36,'scale':scale,'foot_y':480,'canvas':[768,512],'animations':{k:v[0] for k,v in anims.items()}};p.write_text(json.dumps(m,ensure_ascii=False,indent=2))
    print('CAR V4 INSTALLED',scale,bounds)
if __name__=='__main__':install()
