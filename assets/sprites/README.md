# Potion sprites — final

Cut from your transparent PNG. Each was found by its own alpha, trimmed tight,
squared off with a margin, and cleaned of stray marks.

| File | Size | Export slot |
|---|---|---|
| `bottle.png` | 265 × 360 | Bottle Texture |
| `mote_sleep.png` | 128 × 128 | Mote Texture |
| `mote_sun.png` | 128 × 128 | Worry Texture |
| `skill_hand.png` | 128 × 128 | Skill Hand Icon |
| `skill_moon.png` | 128 × 128 | Skill Moon Icon |
| `skill_mouth.png` | 128 × 128 | Skill Mouth Icon |

Motes got a 12% margin, icons 6%. The margin matters for the motes because the
game scales them slightly on catch, and a sprite drawn edge to edge clips.

The bottle is 265 wide rather than 240 — it's drawn a little wider than the
template box. Nothing depends on that; the game reads the texture's real size
for the fill maths.
