---
description: Mandatory Art Director policy for all storybook illustrations and kids icons in Al-Sakeenah (براعم السكينة).
trigger: always_on
---

# Art Director Policy — براعم السكينة (Al-Sakeenah)

1. **Strict Prohibition on Procedural Python Drawing:**
   - NEVER use Python (`PIL` / `ImageDraw` / `Canvas` / geometric primitives) to draw characters, hands, feet, animals, or storybook menu icons.
   - Python may ONLY be used for image **post-processing** (corner flood-fill background transparency removal, resizing, WebP compression).

2. **Mandatory Image Generation Engine:**
   - ALL children's illustrations and storybook icons MUST be generated via `invoke_subagent(TypeName: "image-generator")` (Nano Banana).
   - ALWAYS reference an existing approved style-anchor image path in the brief to keep a cohesive picture-book aesthetic across the entire app.

3. **Al-Sakeenah Kids Style Guide:**
   - Core prompt template:
     `Cute friendly flat children's storybook illustration, warm pastel colors, soft clean outlines, centered composition, pure solid white background, NO text, NO letters, NO numbers`

4. **Strict Islamic Guidelines:**
   - The Holy Quran (Mushaf) MUST be depicted as an open book with warm golden light and sparkling stars — **NEVER with eyes, a mouth, or facial features**.
   - NEVER depict Prophets (عليهم السلام). Use symbolic scenes (ark, Kaaba, hoopoe, whale, mosque, nature) instead.
   - Children depicted in Wudu/Prayer illustrations must wear neat, modest, cheerful clothing.

5. **Mandatory Post-Processing & Visual QA:**
   - Run `tools/art_director/postprocess.py` on every generated image to produce clean transparent `280×280` WebP (`quality=82`, target `< 25 KB` per asset) using corner flood-fill with soft anti-aliased edge feathering (preserving interior white highlights!).
   - Visually inspect EVERY generated asset via `read_file` before accepting it (checking finger counts, clarity for a 3-year-old, zero stray text/letters, and clean transparent edges).
