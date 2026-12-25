#!/usr/bin/env python3
"""
pixelize.py — 레스터 이미지를 '진짜 그리드에 맞는' 픽셀아트로 변환.

원리: ① 목표 가로해상도로 다운스케일(블록1=픽셀1 → 그리드 절대 안 틀어짐)
      ② 팔레트를 N색으로 양자화(+선택 디더링)
      ③ 표시용으로 니어레스트 정수배 확대(가장자리 안 뭉개짐)

사용:
  python3 scripts/pixelize.py 입력.png --width 192 --colors 24
  python3 scripts/pixelize.py 입력.png -w 160 -c 16 --dither --out out.png --scale 6

옵션:
  -w/--width   목표 가로 픽셀수(= 그리드 촘촘함). 작을수록 더 '픽셀'스러움. 기본 192
  -c/--colors  팔레트 색 수. 적을수록 더 레트로. 기본 24
  --dither     디더링 켜기(그라데이션을 점박이로). 기본 꺼짐(깔끔)
  --scale      확대 미리보기 배율(니어레스트). 0이면 미리보기 안 만듦. 기본 6
  --out        결과(작은 픽셀 원본) 경로. 미지정 시 입력명_pxW_cC.png
"""
import argparse
import os
from PIL import Image


def pixelize(src_path, width, colors, dither, scale, out_path=None):
    im = Image.open(src_path).convert("RGB")
    w0, h0 = im.size
    # ① 다운스케일 — 비율 유지. LANCZOS로 평균내어 줄인 뒤 양자화(니어로 줄이면 정보 손실 큼)
    height = max(1, round(width * h0 / w0))
    small = im.resize((width, height), Image.LANCZOS)
    # ② 팔레트 양자화 (이미지에서 적응형 팔레트 추출)
    dmode = Image.FLOYDSTEINBERG if dither else Image.NONE
    q = small.quantize(colors=colors, method=Image.MEDIANCUT, dither=dmode)
    small = q.convert("RGB")

    base, _ = os.path.splitext(src_path)
    if out_path is None:
        out_path = f"{base}_px{width}_c{colors}{'_d' if dither else ''}.png"
    small.save(out_path)  # 진짜 픽셀 원본 (width x height)

    preview_path = None
    if scale and scale > 0:
        preview = small.resize((width * scale, height * scale), Image.NEAREST)
        preview_path = out_path.replace(".png", f"_x{scale}.png")
        preview.save(preview_path)
    return out_path, (width, height), preview_path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input")
    ap.add_argument("-w", "--width", type=int, default=192)
    ap.add_argument("-c", "--colors", type=int, default=24)
    ap.add_argument("--dither", action="store_true")
    ap.add_argument("--scale", type=int, default=6)
    ap.add_argument("--out", default=None)
    a = ap.parse_args()
    out, size, prev = pixelize(a.input, a.width, a.colors, a.dither, a.scale, a.out)
    print(f"OK  grid={size[0]}x{size[1]}  colors={a.colors}  dither={a.dither}")
    print(f"    pixel: {out}")
    if prev:
        print(f"    preview: {prev}")


if __name__ == "__main__":
    main()
