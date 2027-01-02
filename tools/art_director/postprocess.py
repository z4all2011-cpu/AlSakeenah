"""Post-processor for Nano Banana (image-generator) storybook illustrations.

Removes ONLY the exterior pure-white background using 4-corner BFS flood-fill
(preserving interior white clouds, Mushaf pages, eyes, and water sparkles),
applies smooth 1px edge anti-aliasing, centers with balanced margin, and writes
a lightweight 280x280 WebP (< 25 KB typical).
"""

from collections import deque
import os
import sys
from PIL import Image


def is_near_white(r: int, g: int, b: int, thresh: int = 236, max_chroma: int = 26) -> bool:
    hi = max(r, g, b)
    lo = min(r, g, b)
    return hi >= thresh and (hi - lo) <= max_chroma


def postprocess_image(
    src_path: str,
    dst_webp_path: str,
    out_size: int = 280,
    quality: int = 82,
) -> int:
    img = Image.open(src_path).convert("RGBA")
    # Downscale to 560x560 working size first for fast, silky flood-fill + 2x supersampling
    work_size = out_size * 2
    img.thumbnail((work_size, work_size), Image.Resampling.LANCZOS)
    w, h = img.size
    px = img.load()

    bg = bytearray(w * h)
    q = deque()

    # Seed BFS from all 4 border edges where pixel is near-white
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, a = px[x, y]
            if a == 0 or is_near_white(r, g, b):
                idx = y * w + x
                if not bg[idx]:
                    bg[idx] = 1
                    q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, a = px[x, y]
            if a == 0 or is_near_white(r, g, b):
                idx = y * w + x
                if not bg[idx]:
                    bg[idx] = 1
                    q.append((x, y))

    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not bg[idx]:
                    r, g, b, a = px[nx, ny]
                    if a == 0 or is_near_white(r, g, b):
                        bg[idx] = 1
                        q.append((nx, ny))

    # Clear exterior background pixels
    for y in range(h):
        row_off = y * w
        for x in range(w):
            if bg[row_off + x]:
                px[x, y] = (0, 0, 0, 0)

    # Soft 1-2px anti-aliased fringe cleanup on boundary pixels touching exterior bg
    for y in range(1, h - 1):
        row_off = y * w
        for x in range(1, w - 1):
            if bg[row_off + x]:
                continue
            touches_bg = (
                bg[row_off + x - 1]
                or bg[row_off + x + 1]
                or bg[row_off - w + x]
                or bg[row_off + w + x]
            )
            if touches_bg:
                r, g, b, a = px[x, y]
                lum = (r + g + b) / 3.0
                if lum > 222:
                    new_a = int(max(0, min(255, (255.0 - lum) / 33.0 * 255.0)))
                    px[x, y] = (r, g, b, min(a, new_a))

    # Tight crop non-transparent content & center cleanly on square canvas with 6% padding
    bbox = img.getbbox()
    if bbox:
        cropped = img.crop(bbox)
    else:
        cropped = img

    cw, ch = cropped.size
    max_side = max(cw, ch)
    pad = int(max_side * 0.06)
    canvas_side = max_side + pad * 2
    square = Image.new("RGBA", (canvas_side, canvas_side), (0, 0, 0, 0))
    square.paste(cropped, ((canvas_side - cw) // 2, (canvas_side - ch) // 2), cropped)

    final_img = square.resize((out_size, out_size), Image.Resampling.LANCZOS)
    os.makedirs(os.path.dirname(dst_webp_path), exist_ok=True)
    final_img.save(dst_webp_path, "WEBP", quality=quality, method=6)
    return os.path.getsize(dst_webp_path)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python postprocess.py <src_image> <dst_webp> [size=280] [quality=82]")
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2]
    size = int(sys.argv[3]) if len(sys.argv) > 3 else 280
    qual = int(sys.argv[4]) if len(sys.argv) > 4 else 82
    out_bytes = postprocess_image(src, dst, out_size=size, quality=qual)
    print(f"POSTPROCESSED {os.path.basename(dst)} -> {out_bytes / 1024:.1f} KB")
