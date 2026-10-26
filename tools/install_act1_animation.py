#!/usr/bin/env python3
"""Split generated drawings; never fabricate/interpolate animation frames.
Component masks avoid cutting a tail that crosses an imperfect generated grid.
All frames of a character share ONE scale. Original alpha is retained.
"""
from pathlib import Path
import json, math
import cv2
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/act1';SRC=OUT/'source/animation-v2'
manifest={}
def extract(name,cols,rows):
    image=Image.open(SRC/f'{name}.png').convert('RGBA');a=np.array(image)
    n,labels,stats,centers=cv2.connectedComponentsWithStats((a[:,:,3]>120).astype('uint8'))
    ids=[i for i in range(1,n) if stats[i,4]>1500]
    assert len(ids)==cols*rows,(name,'subjects',len(ids))
    # Row sort must use center, not the first raised wing/hand pixel.
    ids.sort(key=lambda i:centers[i,1])
    ids=[i for y in range(rows) for i in sorted(ids[y*cols:(y+1)*cols],key=lambda i:centers[i,0])]
    cells=[]
    for i in ids:
        x,y,w,h,area=map(int,stats[i]);pad=3
        x0,y0=max(0,x-pad),max(0,y-pad);x1,y1=min(image.width,x+w+pad),min(image.height,y+h+pad)
        crop=a[y0:y1,x0:x1].copy()
        mask=cv2.dilate((labels[y0:y1,x0:x1]==i).astype('uint8'),np.ones((5,5),np.uint8))
        crop[:,:,3]*=mask
        cells.append(Image.fromarray(crop))
    return cells

def write(name,cells,anims,reference_height=None):
    dest=OUT/name/'animation';dest.mkdir(exist_ok=True)
    # No per-frame scaling: preserve the proportions of motion and squash.
    scale=min(470/max(c.width for c in cells),450/max(c.height for c in cells))
    if reference_height:scale=min(scale,reference_height/max(c.height for c in cells))
    for i,c in enumerate(cells):
        c=c.resize((round(c.width*scale),round(c.height*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(512,512))
        pos=((512-c.width)//2,480-c.height)
        if name=='dove':
            pixels=np.array(c); yy,xx=np.indices((c.height,c.width))
            # Anchor the head's red cap, not the changing wing-tip bounding box.
            red=(pixels[:,:,0]>pixels[:,:,1]*1.5)&(pixels[:,:,0]>pixels[:,:,2]*1.3)&(pixels[:,:,3]>120)&(xx>c.width*.45)&(yy<c.height*.65)
            if red.any():pos=(round(330-float(xx[red].mean())),round(225-float(yy[red].mean())))
        canvas.alpha_composite(c,pos);canvas.save(dest/f'{i}.png')
    lines=[f'[gd_resource type="SpriteFrames" load_steps={len(cells)+7} format=3]']
    for i in range(len(cells)):
        lines.append(f'[ext_resource type="Texture2D" path="res://assets/act1/{name}/animation/{i}.png" id="n{i}"]')
    for i in range(6 if name not in ['dove','chihuahua'] else 3):
        lines.append(f'[ext_resource type="Texture2D" path="res://assets/act1/{name}/{i}.png" id="o{i}"]')
    entries=[]
    for anim,(seq,fps,loop) in anims.items():
        frames=','.join('{"duration":1.0,"texture":ExtResource("%s")}'%i for i in seq)
        entries.append('{"frames":[%s],"loop":%s,"name":&"%s","speed":%s}'%(frames,str(loop).lower(),anim,fps))
    lines+=['[resource]','animations = ['+',\n'.join(entries)+']']
    (OUT/name/f'{name}_frames.tres').write_text('\n'.join(lines))
    manifest[name]={'new_unique_drawings':len(cells),'scale':scale,'foot_y':480,'animations':{k:v[0] for k,v in anims.items()}}

def seq(start,n=6):return [f'n{i}' for i in range(start,start+n)]
for name in ['fungus_car','snake']:
    c=extract(name,6,4)
    # Match the old maximum body height, so collision/foot placement is stable.
    write(name,c,{'idle':(seq(0),6,True),'walk':(seq(6),10,True),'warn':(seq(12,2),4,True),'attack':(seq(12),8,False),'shoot':(seq(18),8,False),'recover':(seq(0),5,True),'hit':(['o4'],8,False),'enrage':(['o5'],8,False)},340 if name=='fungus_car' else 400)
for name in ['pearl','max']:
    c=extract(name,6,3)
    gesture=seq(12)
    if name=='max':
        # Reject AI arm-switch frames. Only coherent one-arm drawings (discard the arm-switch frame 3).
        g=extract('max-gesture-candidate',3,2)
        # Normalize this separately generated set to the same body height as row1.
        target=sum(x.height for x in c[:6])/6
        g=[x.resize((round(x.width*target/x.height),round(target)),Image.Resampling.LANCZOS) for x in g]
        c=c[:12]+[g[i] for i in [0,1,2,4,5]]
        gesture=['n12','n13','n14','n15','n16']
    anims={'idle':(seq(0),5,True),'walk':(seq(0),5,True),'talk':(seq(6),8,True),'gesture':(gesture,5,False)}
    for anim,i in [('happy',1),('annoyed',2),('shy',3),('bless',4),('laugh',5)]:anims[anim]=([f'o{i}'],8,False)
    write(name,c,anims)
c=extract('companions',4,4)
for name,frames,anim in [('dove',c[:8],'fly'),('chihuahua',c[8:],'run')]:
    write(name,frames,{'idle':(seq(0,8),10,True),'walk':(seq(0,8),12,True),anim:(seq(0,8),12,True)})
(OUT/'animation_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
print('ANIMATION INSTALLED', {k:v['new_unique_drawings'] for k,v in manifest.items()})

# A complete legacy reinstall must preserve the approved long-body snake revision.
if (OUT/"source/snake-v3/slither-bite.png").exists():
    from install_snake_v3 import install
    install()

if (OUT/"source/car-v3/drive-brake.png").exists():
    from install_car_v3 import install as install_car
    install_car()

if (OUT/"source/car-v4/drive-brake.png").exists():
    from install_car_v4 import install as install_big_car
    install_big_car()

# Preserve approved Pearl redesign after all legacy installations.
if (OUT/"source/pearl-v4/moods.png").exists():
    from install_pearl_v4 import install as install_pearl
    install_pearl()
