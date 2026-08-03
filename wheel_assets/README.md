# The Last Words — placeholder wheel assets

All four ring PNGs are **1024 x 1024** with the wheel center at the exact center of
the image. Drop all four Sprite2D nodes at the same position and they line up
perfectly — no offset math needed.

## Ring geometry (pixels, at 1:1 scale)

| File | Represents | Inner radius | Outer radius | Slots | Degrees per slot |
|---|---|---|---|---|---|
| ring_1.png | Good / bad | 30 | 120 | 2 | 180 |
| ring_2.png | Childhood | 120 | 230 | 8 | 45 |
| ring_3.png | Midlife | 230 | 350 | 12 | 30 |
| ring_4.png | Before death | 350 | 500 | 18 | 20 |

Use the inner/outer radii for the mouse hit test: a click belongs to a ring if its
distance from the wheel center falls between that ring's two radii.

## Slot convention

Slot **0** is centered at 12 o'clock. Divider lines sit on slot *boundaries*, so
slot i's center angle is:

    -90 degrees + i * (360.0 / slot_count)

(In radians: `-PI/2 + i * TAU / slot_count`.)

## Symbols

`symbols/sym_01.png` .. `sym_18.png` — numbered tokens, 128 x 128.
`symbols/sym_good.png`, `sym_bad.png` — the two inner-ring options (G / B).

Ring 2 uses tokens 1-8, ring 3 uses 1-12, ring 4 uses 1-18.
Place a symbol at radius `(inner + outer) / 2` using the slot angle above.

## pointer.png

64 x 80 selection marker, tip at the bottom. Park it above the wheel, outside
ring 4, pointing down at the 12 o'clock slot. It does NOT rotate — the rings move
under it.

## Import notes

Colors are near-white on transparent, sized for a dark background. If your
background is light, tint the sprites via each Sprite2D's Modulate property
instead of regenerating the art.
