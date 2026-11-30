#!/usr/bin/env python3
"""Resize a generated hero to 1280x720 JPEG for the app bundle."""
from __future__ import annotations
import argparse
from pathlib import Path
from PIL import Image

def compress(src: Path, dest: Path, size=(1280, 720), quality=78) -> int:
    im = Image.open(src).convert("RGB")
    w, h = im.size
    target_ratio = size[0] / size[1]
    ratio = w / h
    if abs(ratio - target_ratio) > 0.01:
        if ratio > target_ratio:
            new_w = int(h * target_ratio)
            left = (w - new_w) // 2
            im = im.crop((left, 0, left + new_w, h))
        else:
            new_h = int(w / target_ratio)
            top = (h - new_h) // 2
            im = im.crop((0, top, w, top + new_h))
    im = im.resize(size, Image.Resampling.LANCZOS)
    dest.parent.mkdir(parents=True, exist_ok=True)
    im.save(dest, "JPEG", quality=quality, optimize=True, progressive=True, subsampling=2)
    return dest.stat().st_size

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("src")
    parser.add_argument("dest")
    parser.add_argument("--quality", type=int, default=78)
    args = parser.parse_args()
    size = compress(Path(args.src), Path(args.dest), quality=args.quality)
    print(f"{args.dest} {size} bytes")

if __name__ == "__main__":
    main()
