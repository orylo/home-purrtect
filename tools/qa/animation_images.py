"""Pixel-level sprite checks: repeated filenames cannot inflate frame counts."""
from pathlib import Path
from PIL import Image
import hashlib,json
root=Path(__file__).resolve().parents[2]
out={}
for d in (root/'assets/act1').glob('*/animation*'):

    if d.parent.name=='source':continue
    files=list(d.glob('*.png')); hashes=set();edges=0
    for p in files:
        im=Image.open(p);hashes.add(hashlib.sha256(im.tobytes()).hexdigest())
        b=im.getchannel('A').point(lambda x:255 if x>120 else 0).getbbox()
        edges+=int(b[0]==0 or b[1]==0 or b[2]==im.width or b[3]==im.height)
    out[d.parent.name+('/'+d.name)]={'files':len(files),'distinct_pixel_images':len(hashes),'clipped_canvas_edges':edges}
(root/'docs/reports/act1-animation-images.json').write_text(json.dumps(out,indent=2))
assert len(out)==7 and all(v['files']==v['distinct_pixel_images'] and v['clipped_canvas_edges']==0 for v in out.values()),out
print('ANIMATION IMAGES OK',sum(v['files'] for v in out.values()))
