#!/usr/bin/env python
"""把生成图处理成可用素材：抠白底、去边缘残留、裁到内容边界。

用法:
    python tools/prep_art.py <输入文件> <输出文件> [--pad 8] [--keep-canvas]

生成的图默认是白底 RGB，不能直接作为精灵使用；这里把接近纯白的像素
转为透明，并按 alpha 边界裁剪，便于在 Godot 里按统一尺寸摆放。
"""

import argparse
import os

from PIL import Image


def key_white(img: Image.Image, hard: int = 238, soft: int = 210) -> Image.Image:
    """把接近纯白的背景变成透明，soft..hard 之间做线性羽化，保留描边。"""
    img = img.convert("RGBA")
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, _a = px[x, y]
            mn = min(r, g, b)
            if mn >= hard:
                px[x, y] = (r, g, b, 0)
            elif mn >= soft:
                alpha = int(255 * (hard - mn) / float(hard - soft))
                px[x, y] = (r, g, b, alpha)
    return img


def trim(img: Image.Image, pad: int = 8) -> Image.Image:
    bbox = img.getchannel("A").getbbox()
    if bbox is None:
        return img
    left, top, right, bottom = bbox
    w, h = img.size
    return img.crop(
        (
            max(0, left - pad),
            max(0, top - pad),
            min(w, right + pad),
            min(h, bottom + pad),
        )
    )


def process(src: str, dst: str, pad: int, keep_canvas: bool) -> None:
    img = key_white(Image.open(src))
    if not keep_canvas:
        img = trim(img, pad)
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    img.save(dst)
    print("%s -> %s %s" % (os.path.basename(src), os.path.basename(dst), img.size))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("src")
    parser.add_argument("dst")
    parser.add_argument("--pad", type=int, default=8)
    parser.add_argument("--keep-canvas", action="store_true")
    args = parser.parse_args()
    process(args.src, args.dst, args.pad, args.keep_canvas)


if __name__ == "__main__":
    main()
