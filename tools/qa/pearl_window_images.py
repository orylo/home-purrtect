from pathlib import Path
from PIL import Image
import hashlib,json
root=Path(__file__).resolve().parents[2]
files=[p for p in (root/'assets/act1/pearl/window').glob('*.png') if p.name!='background.png']
assert len(files)==24
hashes=set()
for p in files:
    im=Image.open(p);assert im.size==(512,512) and im.mode=='RGBA',p
    b=im.getchannel('A').point(lambda v:255 if v>120 else 0).getbbox()
    assert b and b[0]>0 and b[1]>0 and b[2]<512 and b[3]<512,(p,b)
    hashes.add(hashlib.sha256(im.tobytes()).hexdigest())
assert len(hashes)==24
report={'drawings':24,'distinct':len(hashes),'clipped_edges':0,'canvas':[512,512]}
(root/'docs/reports/pearl-window/images.json').write_text(json.dumps(report,indent=2))
print('PEARL WINDOW IMAGES OK',report)
