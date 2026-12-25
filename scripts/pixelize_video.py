#!/usr/bin/env python3
"""
pixelize_video.py — 영상을 '그리드 정렬 + 깜빡임 없는' 픽셀아트 영상으로 변환.

핵심: 전 프레임이 **하나의 공유 팔레트**를 쓰게 해서 프레임마다 색이 흔들리는
      (플리커) 현상을 막는다. 그 외엔 이미지 픽셀화와 동일(다운스케일→양자화→니어확대).

필요: opencv-python(cv2) + Pillow  (시스템 ffmpeg 불필요)

사용:
  python3 scripts/pixelize_video.py 입력.mp4 -w 224 -c 24 --out 출력.mp4
"""
import argparse
import cv2
import numpy as np
from PIL import Image, ImageEnhance


def enhance(img, sat, con):
    """채도(sat)·대비(con) 부스트. 1.0=그대로. 다운스케일 직후 양자화 '전에' 적용."""
    if sat != 1.0:
        img = ImageEnhance.Color(img).enhance(sat)
    if con != 1.0:
        img = ImageEnhance.Contrast(img).enhance(con)
    return img


def build_shared_palette(cap, width, colors, sat, con, sample=24):
    """영상 전체에서 프레임을 골고루 샘플 → 한 장으로 이어붙여 → 공유 팔레트 추출."""
    total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT)) or 1
    idxs = np.linspace(0, max(total - 1, 0), min(sample, total)).astype(int)
    tiles = []
    for i in idxs:
        cap.set(cv2.CAP_PROP_POS_FRAMES, int(i))
        ok, fr = cap.read()
        if not ok:
            continue
        rgb = cv2.cvtColor(fr, cv2.COLOR_BGR2RGB)
        h0, w0 = rgb.shape[:2]
        th = max(1, round(width * h0 / w0))
        small = enhance(Image.fromarray(rgb).resize((width, th), Image.LANCZOS), sat, con)
        tiles.append(np.array(small))
    stack = np.vstack(tiles)
    pal_img = Image.fromarray(stack).quantize(colors=colors, method=Image.MEDIANCUT)
    cap.set(cv2.CAP_PROP_POS_FRAMES, 0)
    return pal_img  # P 모드 (공유 팔레트 보유)


def pixelize_video(src, width, colors, dither, scale, out, sat=1.0, con=1.0):
    cap = cv2.VideoCapture(src)
    fps = cap.get(cv2.CAP_PROP_FPS) or 24.0
    w0 = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    h0 = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    gw, gh = width, max(1, round(width * h0 / w0))
    ow, oh = gw * scale, gh * scale

    pal = build_shared_palette(cap, width, colors, sat, con)
    dmode = Image.FLOYDSTEINBERG if dither else Image.NONE

    fourcc = cv2.VideoWriter_fourcc(*"mp4v")
    vw = cv2.VideoWriter(out, fourcc, fps, (ow, oh))
    n = 0
    while True:
        ok, fr = cap.read()
        if not ok:
            break
        rgb = Image.fromarray(cv2.cvtColor(fr, cv2.COLOR_BGR2RGB))
        small = enhance(rgb.resize((gw, gh), Image.LANCZOS), sat, con)
        q = small.quantize(palette=pal, dither=dmode).convert("RGB")  # ★공유 팔레트로 매핑
        big = q.resize((ow, oh), Image.NEAREST)
        vw.write(cv2.cvtColor(np.array(big), cv2.COLOR_RGB2BGR))
        n += 1
    cap.release()
    vw.release()
    return out, (gw, gh), n, fps


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input")
    ap.add_argument("-w", "--width", type=int, default=224)
    ap.add_argument("-c", "--colors", type=int, default=24)
    ap.add_argument("--dither", action="store_true")
    ap.add_argument("--scale", type=int, default=4)
    ap.add_argument("--saturation", type=float, default=1.0, help="채도 부스트(1.0=원본, 1.4~1.8 권장)")
    ap.add_argument("--contrast", type=float, default=1.0, help="대비 부스트(1.0=원본)")
    ap.add_argument("--out", default=None)
    a = ap.parse_args()
    out = a.out or a.input.rsplit(".", 1)[0] + f"_px{a.width}_c{a.colors}.mp4"
    o, grid, n, fps = pixelize_video(a.input, a.width, a.colors, a.dither, a.scale, out,
                                     a.saturation, a.contrast)
    print(f"OK  grid={grid[0]}x{grid[1]}  colors={a.colors}  frames={n}  fps={fps:.0f}")
    print(f"    out: {o}")


if __name__ == "__main__":
    main()
