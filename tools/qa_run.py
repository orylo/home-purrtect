#!/usr/bin/env python3
"""Run real Godot regression suites, fail on engine errors even with exit status 0."""
from pathlib import Path
import argparse, subprocess, sys, json, time
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--godot',default='/Applications/Godot.app/Contents/MacOS/Godot');p.add_argument('--filter',default='');a=p.parse_args()
names=['act1_state','items','jump_cancel','boss_patterns','boss_combat','boss_timing','snake_reentry','car_renewal','car_tells','car_proportions','animation','pearl_redesign','boss_scale','skills','unlocks','unlock_flow','shop_ux','gameover','home_bounds','flow']
results=[]
for name in names:
    if a.filter and a.filter not in name:continue
    start=time.monotonic()
    proc=subprocess.run([a.godot,'--headless','--path',str(ROOT),'--fixed-fps','60','--script',f'tools/qa/{name}.gd','--','--smoke'],cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=90)
    errors=[l for l in proc.stdout.splitlines() if 'ERROR:' in l or 'SCRIPT ERROR:' in l or 'leaked' in l]
    ok=proc.returncode==0 and not errors and ' OK' in proc.stdout
    row={'test':name,'ok':ok,'exit':proc.returncode,'seconds':round(time.monotonic()-start,2),'errors':errors}
    results.append(row)
    out=ROOT/'docs/reports/act1-qa';out.mkdir(exist_ok=True)
    (out/f'{name}.log').write_text(proc.stdout)
    print(name,'PASS' if ok else 'FAIL',row['seconds'],'s',flush=True)
    if not ok:print(proc.stdout)
(ROOT/'docs/reports/act1-qa/results.json').write_text(json.dumps(results,ensure_ascii=False,indent=2))
sys.exit(0 if all(r['ok'] for r in results) else 1)
