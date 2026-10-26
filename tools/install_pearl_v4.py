#!/usr/bin/env python3
"""Mechanically slice approved transparent Pearl drawings; no painted/interpolated pixels."""
from pathlib import Path
import json, hashlib
import cv2
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/act1/source/pearl-bold-v7'
if not (SRC/'idle.png').exists():SRC=ROOT/'assets/act1/source/pearl-eyelines-v6'
if not (SRC/'idle.png').exists():SRC=ROOT/'assets/act1/source/pearl-eyes-v5'
if not (SRC/'idle.png').exists():SRC=ROOT/'assets/act1/source/pearl-v4'
DEST=ROOT/'assets/act1/pearl'
def cells(name):
    image=Image.open(SRC/f'{name}.png').convert('RGBA');a=np.array(image)
    n,labels,stats,centers=cv2.connectedComponentsWithStats((a[:,:,3]>120).astype('uint8'))
    ids=[i for i in range(1,n) if stats[i,4]>1500]
    # Reject narrow generated edge strips; these are not actor/hand islands.
    ids=[i for i in ids if not (stats[i,0]==0 and stats[i,2]<80)]
    assert len(ids)==6,(name,len(ids))
    ids.sort(key=lambda i:centers[i,1]);ids=[i for row in range(2) for i in sorted(ids[row*3:row*3+3],key=lambda i:centers[i,0])]
    result=[]
    for i in ids:
        x,y,w,h,_=map(int,stats[i]);x0,y0=max(0,x-3),max(0,y-3)
        x1,y1=min(image.width,x+w+3),min(image.height,y+h+3)
        crop=a[y0:y1,x0:x1].copy()
        mask=cv2.dilate((labels[y0:y1,x0:x1]==i).astype('uint8'),np.ones((5,5),np.uint8))
        crop[:,:,3]*=mask
        result.append(Image.fromarray(crop))
    return result

def bake(group,frames,offset=0):
    # One scale per separately generated sheet, never per animation frame.
    scale=442/max(f.height for f in frames)
    for i,im in enumerate(frames):
        im=im.resize((round(im.width*scale),round(im.height*scale)),Image.Resampling.LANCZOS)
        a=np.array(im);ys,xs=np.nonzero((a[:,:,3]>120)&(np.indices(a.shape[:2])[0]>im.height-35))
        anchor=(xs.min()+xs.max())/2 if len(xs) else im.width/2
        canvas=Image.new('RGBA',(512,512));canvas.alpha_composite(im,(round(256-anchor),480-im.height))
        bounds=canvas.getchannel('A').point(lambda a:255 if a>120 else 0).getbbox()
        assert bounds[0]>0 and bounds[1]>0 and bounds[2]<512 and bounds[3]<512,(group,i,bounds)
        path=DEST/(f'{i}.png' if group=='moods' else f'animation/{i+offset}.png')
        path.parent.mkdir(parents=True,exist_ok=True);canvas.save(path)
    return scale

def install():
    scales={'moods':bake('moods',cells('moods'))}
    for j,name in enumerate(['idle','talk','gesture','seated']):scales[name]=bake(name,cells(name),j*6)
    paths=[f'{i}.png' for i in range(6)]+[f'animation/{i}.png' for i in range(24)]
    lines=['[gd_resource type="SpriteFrames" load_steps=31 format=3]']
    for i,path in enumerate(paths):lines.append(f'[ext_resource type="Texture2D" path="res://assets/act1/pearl/{path}" id="f{i}"]')
    anims={'idle':(list(range(6,12)),5,True),'walk':(list(range(6,12)),5,True),'talk':(list(range(12,18)),8,True),'gesture':(list(range(18,24)),6,False),'seated':(list(range(24,30)),5,True)}
    for i,name in enumerate(['neutral','happy','annoyed','shy','bless','laugh']):anims[name]=([i],8,False)
    entries=[]
    for name,(seq,fps,loop) in anims.items():
        fs=','.join('{"duration":1.0,"texture":ExtResource("f%d")}'%i for i in seq)
        entries.append('{"frames":[%s],"loop":%s,"name":&"%s","speed":%s}'%(fs,str(loop).lower(),name,fps))
    lines+=['[resource]','animations = ['+',\n'.join(entries)+']']
    (DEST/'pearl_frames.tres').write_text('\n'.join(lines))
    manifest={'drawings':30,'canvas':[512,512],'foot_y':480,'scales':scales,'animations':{n:s for n,(s,_,_) in anims.items()},'sources':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in SRC.glob('*.png')}}
    (SRC/'manifest.json').write_text(json.dumps(manifest,indent=2))
    print('PEARL V4 INSTALLED 30 DRAWINGS')
if __name__=='__main__':install()
