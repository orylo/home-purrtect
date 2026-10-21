#!/usr/bin/env python3
"""Mechanical atlas slicing, common-size normalization, and SpriteFrames baking.
No image generation or painting: source PNGs are preserved unchanged.
Run with /usr/bin/python3 (Pillow is bundled on this workstation).
"""
from pathlib import Path
import json
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets/act1'
manifest = {}
def bake(name, indices, animations, foots=None):
    sheet = Image.open(OUT / 'source' / f'{name}.png').convert('RGBA')
    cw,ch = sheet.width//3,sheet.height//2
    cells=[]
    for i in indices:
        cell=sheet.crop(((i%3)*cw,(i//3)*ch,(i%3+1)*cw,(i//3+1)*ch))
        # Bounds only locate ink; original alpha remains intact.
        bounds=cell.getchannel('A').point(lambda a:255 if a>100 else 0).getbbox()
        cells.append((cell,bounds))
    maxw=max(b[2]-b[0] for _,b in cells);maxh=max(b[3]-b[1] for _,b in cells)
    scale=min(470/maxw,450/maxh)
    dest=OUT/name;dest.mkdir(exist_ok=True)
    for n,(cell,b) in enumerate(cells):
        crop=cell.crop(b)
        crop=crop.resize((round(crop.width*scale),round(crop.height*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(512,512))
        canvas.alpha_composite(crop,((512-crop.width)//2,480-crop.height))
        canvas.save(dest/f'{n}.png')
    lines=['[gd_resource type="SpriteFrames" load_steps=%d format=3]'%(len(cells)+1)]
    for i in range(len(cells)):
        lines.append(f'[ext_resource type="Texture2D" path="res://assets/act1/{name}/{i}.png" id="{i+1}"]')
    lines+=['[resource]','animations = [']
    anims=[]
    for anim,seq in animations.items():
        frames=','.join('{"duration":1.0,"texture":ExtResource("%d")}'%(i+1) for i in seq)
        anims.append('{"frames":[%s],"loop":%s,"name":&"%s","speed":8.0}'%(frames,'true' if anim in ('idle','walk','fly','run') else 'false',anim))
    lines.append(',\n'.join(anims)+']')
    (dest/f'{name}_frames.tres').write_text('\n'.join(lines))
    manifest[name]={'source':f'assets/act1/source/{name}.png','cells':len(cells),'canvas':[512,512],'foot_y':480,'scale':scale,'animations':animations}
for name in ['pearl','max','cheese_cut']:
    bake(name,range(6),{'idle':[0],'walk':[0],'happy':[1],'annoyed':[2],'shy':[3],'bless':[4],'laugh':[5]})
for name in ['fungus_car','snake']:
    bake(name,range(6),{'idle':[0],'walk':[0],'warn':[1],'attack':[1,2,2,0],'shoot':[1,3,3,0],'hit':[4],'recover':[4],'enrage':[5]})
# Split companion species into their own atlases without painting pixels.
sheet=Image.open(OUT/'source/companions.png').convert('RGBA')
for name,indices in [('dove',range(3)),('chihuahua',range(3,6))]:
    # Bake accepts a named source, keep source provenance in the manifest.
    import shutil
    shutil.copyfile(OUT/'source/companions.png',OUT/f'source/{name}.png')
    bake(name,indices,{'idle':[0],'walk':[1,2,1,0],'fly':[0,1,2,1],'run':[1,2,1,0]})
    (OUT/f'source/{name}.png').unlink()
    manifest[name]['source']='assets/act1/source/companions.png'
(OUT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
print('ACT1 ART INSTALLED',list(manifest))
# Six narrative panels: two columns, three rows; trim the storyboard ink gutters.
src=OUT/'source/prologue.png'
if src.exists():
    sheet=Image.open(src).convert('RGB')
    dest=OUT/'prologue';dest.mkdir(exist_ok=True)
    # The generated storyboard has unequal row heights and ink gutters.
    # These are measured source regions, not an assumed equal grid.
    rows=[(0,315),(324,650),(660,1024)]
    cols=[(0,762),(774,1536)]
    for i in range(6):
        x0,x1=cols[i%2];y0,y1=rows[i//2]
        sheet.crop((x0+2,y0+2,x1-2,y1-2)).save(dest/f'{i}.jpg',quality=94)
    print('PROLOGUE PANELS INSTALLED 6')

# Preserve installed sequential v2 frames when rebuilding the original assets.
if (OUT/'source/animation-v2/fungus_car.png').exists():
    import runpy
    runpy.run_path(str(ROOT/'tools/install_act1_animation.py'),run_name='__main__')
