#!/usr/bin/env python3
"""Mechanical atlas slicing for the approved window-specific upper-body poses."""
from pathlib import Path
import json,hashlib
from PIL import Image
import install_pearl_v4 as source
ROOT=Path(__file__).resolve().parents[1]
source.SRC=ROOT/'assets/act1/source/pearl-window'
dest=ROOT/'assets/act1/pearl/window';dest.mkdir(exist_ok=True)
manifest={}
for group in ['idle','talk','gesture','moods']:
    frames=source.cells(group)
    scale=min(455/max(x.width for x in frames),420/max(x.height for x in frames))
    for i,im in enumerate(frames):
        im=im.resize((round(im.width*scale),round(im.height*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(512,512));canvas.alpha_composite(im,((512-im.width)//2,470-im.height));canvas.save(dest/f'{group}_{i}.png')
    manifest[group]={'frames':6,'scale':scale,'source_sha256':hashlib.sha256((source.SRC/f'{group}.png').read_bytes()).hexdigest()}
(source.SRC/'manifest.json').write_text(json.dumps(manifest,indent=2))
print('PEARL WINDOW INSTALLED 24 DRAWINGS')
