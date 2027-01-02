---
name: art-director
description: Generates, post-processes, and visually QA-checks cohesive storybook WebP illustrations for Al-Sakeenah Kids Corner (براعم السكينة) using the built-in image-generator (Nano Banana) subagent.
---

# Art Director Skill (براعم السكينة)

Follow this exact procedure whenever adding or replacing visual illustrations in `assets/kids/`:

## 1. Style Anchor & Prompting
- Always invoke `invoke_subagent(TypeName: "image-generator", Role: "Kids Storybook Illustrator", Prompt: ...)`.
- Include the project style guide verbatim:
  `Cute friendly flat children's storybook illustration, warm pastel colors, soft clean outlines, centered composition, pure solid white background, NO text, NO letters, NO numbers`
- Include a reference path to an approved style anchor (e.g. an existing approved Kids illustration) to preserve matching line weight, pastel shading, and friendly warmth.
- Respect Islamic guidelines: **ZERO eyes/mouth on the Mushaf**; **ZERO depiction of Prophets**.

## 2. Post-Processing (`tools/art_director/postprocess.py`)
- Convert each raw generated image into a clean transparent `280×280` WebP (`quality=82`, `< 25 KB`) using:
  ```powershell
  python tools/art_director/postprocess.py <input_image> <output_webp>
  ```
- The script performs BFS corner flood-fill from all 4 corners to remove ONLY the outer pure-white background (preserving interior white elements like teeth, clouds, pages, and water highlights), applies 1px soft anti-aliased alpha feathering along the silhouette, tight-crops with balanced padding, resizes via `LANCZOS` to `280×280`, and exports lossless-edge lossy WebP (`quality=82`, `method=6`).

## 3. Mandatory Visual Inspection
- Open every final `.webp` using `read_file` to verify:
  1. Anatomically clean hands/feet/faces (exact 5 fingers, no artifacts).
  2. Instantly understandable by a 3-year-old without reading text.
  3. Zero embedded text, letters, or numbers.
  4. Crisp transparent edges with no white halo and no eroded interior white areas.
