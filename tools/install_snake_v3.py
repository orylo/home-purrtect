#!/usr/bin/env python3
"""Install actual generated long-snake drawings, preserving source alpha and one scale."""
from pathlib import Path
import json
import cv2
import numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/act1/source/snake-v3'
DEST=ROOT/'assets/act1/snake/animation-v3'
def extract(path):
    im=Image.open(path).convert('RGBA');a=np.array(im)
    n,labels,stats,centers=cv2.connectedComponentsWithStats((a[:,:,3]>120).astype('uint8'))
    ids=[i for i in range(1,n) if stats[i,4]>1500]
    assert len(ids)==12,(path,len(ids))
    ids.sort(key=lambda i:centers[i,1])
    ids=[i for row in range(4) for i in sorted(ids[row*3:row*3+3],key=lambda i:centers[i,0])]
    cells=[]
    for i in ids:
        x,y,w,h,_=map(int,stats[i]);p=3
        x0,y0=max(x-p,0),max(y-p,0);x1,y1=min(x+w+p,im.width),min(y+h+p,im.height)
        c=a[y0:y1,x0:x1].copy()
        c[:,:,3]*=cv2.dilate((labels[y0:y1,x0:x1]==i).astype('uint8'),np.ones((5,5),np.uint8))
        cells.append(Image.fromarray(c))
    return cells
def install():
    cells=extract(SRC/'slither-bite.png')+extract(SRC/'tail-dive.png')
    scale=min(700/max(c.width for c in cells),400/max(c.height for c in cells))
    DEST.mkdir(parents=True,exist_ok=True)
    bboxes=[]
    sheet=Image.new('RGB',(768*3,540*8),(232,224,205));d=ImageDraw.Draw(sheet)
    for i,c in enumerate(cells):
        c=c.resize((round(c.width*scale),round(c.height*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(768,512));canvas.alpha_composite(c,((768-c.width)//2,480-c.height));canvas.save(DEST/f'{i}.png')
        bboxes.append(canvas.getchannel('A').point(lambda x:255 if x>120 else 0).getbbox())
        xy=(i%3*768,i//3*540);sheet.paste(canvas,xy,canvas);d.text((xy[0]+8,xy[1]+515),f'{i} / {"slither" if i<6 else "bite" if i<12 else "tail" if i<18 else "dive"} {i%6}',fill=(0,0,0))
    sheet.resize((1152,2160)).save(SRC/'contact-sheet.jpg')
    anims={'idle':(list(range(6)),6,True),'walk':(list(range(6)),10,True),'slither':(list(range(6)),10,True),'attack':(list(range(6,12)),6,False),'warn':([6,7],4,True),'recover':(list(range(6)),5,True),'shoot':(list(range(6,12)),6,False),'tail':(list(range(12,18)),6,False),'dive':(list(range(18,24)),6,False),'hit':([4],6,False),'enrage':([6],6,False)}
    lines=['[gd_resource type="SpriteFrames" load_steps=25 format=3]']
    lines += [f'[ext_resource type="Texture2D" path="res://assets/act1/snake/animation-v3/{i}.png" id="f{i}"]' for i in range(24)]
    entries=[]
    for name,(seq,fps,loop) in anims.items():
        frames=','.join('{"duration":1.0,"texture":ExtResource("f%d")}'%i for i in seq)
        entries.append('{"frames":[%s],"loop":%s,"name":&"%s","speed":%s}'%(frames,str(loop).lower(),name,fps))
    (ROOT/'assets/act1/snake/snake_frames.tres').write_text('\n'.join(lines+['[resource]','animations = ['+',\n'.join(entries)+']']))
    (SRC/'manifest.json').write_text(json.dumps({'unique_drawings':24,'canvas':[768,512],'foot_y':480,'scale':scale,'alpha_bounds':bboxes,'animations':anims},indent=2))
    manifest_path=ROOT/'assets/act1/animation_manifest.json'
    manifest=json.loads(manifest_path.read_text())
    manifest['snake']={'revision':'long-body-v3','new_unique_drawings':24,'scale':scale,'foot_y':480,'canvas':[768,512],'animations':{k:v[0] for k,v in anims.items()}}
    manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
    print('SNAKE V3 INSTALLED',scale,bboxes)
if __name__=='__main__':install()
