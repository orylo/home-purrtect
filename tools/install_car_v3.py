#!/usr/bin/env python3
"""Install generated vehicle motion drawings without fabricated interpolation."""
from pathlib import Path
import json
from PIL import Image,ImageDraw
from install_snake_v3 import extract
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/act1/source/car-v3';DEST=ROOT/'assets/act1/fungus_car/animation-v3'
def install():
    cells=extract(SRC/'drive-brake.png')+extract(SRC/'reverse-breakdown.png')
    scale=min(470/max(c.width for c in cells),340/max(c.height for c in cells))
    DEST.mkdir(parents=True,exist_ok=True)
    sheet=Image.new('RGB',(1536,1080*2),(232,224,205));d=ImageDraw.Draw(sheet);bounds=[]
    for i,c in enumerate(cells):
        c=c.resize((round(c.width*scale),round(c.height*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(512,512));canvas.alpha_composite(c,((512-c.width)//2,480-c.height));canvas.save(DEST/f'{i}.png')
        bounds.append(canvas.getchannel('A').point(lambda x:255 if x>120 else 0).getbbox())
        xy=(i%3*512,i//3*270);thumb=canvas.resize((256,256));sheet.paste(thumb,(xy[0],xy[1]),thumb);d.text((xy[0]+260,xy[1]+120),f'{i}: {i%6}',fill='black')
    sheet.save(SRC/'contact-sheet.jpg')
    anims={'idle':([f'o{i}' for i in range(6)],6,True),'walk':([f'n{i}' for i in range(6)],10,True),'drive':([f'n{i}' for i in range(6)],10,True),'attack':([f'n{i}' for i in range(6)],8,False),'brake':([f'n{i}' for i in range(6,12)],6,False),'reverse':([f'n{i}' for i in range(12,18)],6,False),'breakdown':([f'n{i}' for i in range(18,24)],6,True),'recover':([f'n{i}' for i in range(18,24)],6,True),'shoot':([f'o{i}' for i in range(18,24)],8,False),'warn':(['n0','n1'],4,True),'hit':(['n21'],8,False),'enrage':(['n18'],8,False)}
    lines=['[gd_resource type="SpriteFrames" load_steps=49 format=3]']
    lines += [f'[ext_resource type="Texture2D" path="res://assets/act1/fungus_car/animation-v3/{i}.png" id="n{i}"]' for i in range(24)]
    lines += [f'[ext_resource type="Texture2D" path="res://assets/act1/fungus_car/animation/{i}.png" id="o{i}"]' for i in range(24)]
    entries=[]
    for name,(seq,fps,loop) in anims.items():
        frames=','.join('{"duration":1.0,"texture":ExtResource("%s")}'%i for i in seq)
        entries.append('{"frames":[%s],"loop":%s,"name":&"%s","speed":%s}'%(frames,str(loop).lower(),name,fps))
    (ROOT/'assets/act1/fungus_car/fungus_car_frames.tres').write_text('\n'.join(lines+['[resource]','animations = ['+',\n'.join(entries)+']']))
    (SRC/'manifest.json').write_text(json.dumps({'unique_new_drawings':24,'retained_idle_and_shoot':12,'canvas':[512,512],'foot_y':480,'scale':scale,'alpha_bounds':bounds,'animations':anims},indent=2))
    p=ROOT/'assets/act1/animation_manifest.json';m=json.loads(p.read_text());m['fungus_car']={'revision':'car-v3','new_unique_drawings':24,'retained_drawings':12,'scale':scale,'foot_y':480,'animations':{k:v[0] for k,v in anims.items()}};p.write_text(json.dumps(m,ensure_ascii=False,indent=2))
    print('CAR V3 INSTALLED',scale,bounds)
if __name__=='__main__':install()
