# Last Words

A tarot-themed mystery puzzle game built with Godot 4.4, made in 14 days by Mudpond Games for the [GoedWare Summer Jam 2026](https://itch.io/jam/goedware-summer-jam-2026/rate/4861363) on the theme "stargazing."

**[Play now in your browser on itch.io](https://mudpondgames.itch.io/last-words)**

![Last Words title screen art](/assets/backgrounds/bg_title.png)

You are a cartomancer who helps stars send their final words. A star called Mother has a letter to deliver, but she remembers nothing about her life. Search her dreams for clues, read her life in the cards, and work out who the letter is for.

## Features

- A four-ring tarot wheel with the 22 Major Arcana, upright and reversed
- Deduction puzzles where the sky tells you how many rings are right, but never which
- A point-and-click dream to search for clues
- A potion-brewing minigame with three difficulty levels
- An in-game arcana guide
- Hand-drawn art

A playthrough takes about half an hour.

## How to play

1. **Brew** a sleeping potion. Catch the moons and let the suns fall.
2. **Dream.** Click on objects in the star's room to learn who she was.
3. **Read** her life by turning the rings of the wheel until each one shows the right card.
4. **Stargaze** to see how many rings are correct.
5. **Send the letter** to the right person once your reading is solved.

### The wheel

| Ring | Represents |
| --- | --- |
| Innermost | Whether her life was good or bad |
| Second | Childhood |
| Third | The middle of her life |
| Outermost | The time before her death |

You start with five stargazes, and a good brew earns more. Each one you use costs a star. When they run out you can keep playing, but the reading is no longer rated.

### Controls

| Input | Action |
| --- | --- |
| Left-click | Press buttons, examine objects, and advance dialogue |
| Left-click and drag | Turn a ring, or look around a large picture |
| Move the mouse | Steer the bottle while brewing |
| 1, 2, 3 (optional) | Use an unlocked brewing skill |
| Esc (optional) | Close a clue, the letter, or the credits |

## Getting started

```bash
git clone https://github.com/phisera/the-last-words.git
cd the-last-words
```

### Run the web build

The repository includes an exported web build. Serve it over HTTP, since browsers will not load it correctly from a `file://` path:

```bash
python3 -m http.server 8000 --directory export/web
```

Then open <http://localhost:8000>.

### Run from source

1. Install [Godot 4.4](https://godotengine.org/download/archive/).
2. In the Project Manager, choose **Import** and select `project.godot`.
3. Press **F5** to run the game.

The project enables the Godot Super-Wakatime time-tracking plugin, which is not needed to play. If you don't use it, disable it under **Project > Project Settings > Plugins**.

### Export

A Web preset named `GAME JAM` is defined in `export_presets.cfg`. Install the matching export templates, then use **Project > Export**, or run this with Godot on your `PATH`:

```bash
godot --headless --export-release "GAME JAM" export/web/index.html
```

This overwrites the web build in `export/web/`.

## Project structure

| Path | Contents |
| --- | --- |
| `scenes/` | All game scenes |
| `scripts/autoload/` | Global scripts for playthrough state and audio |
| `scripts/screens/` | Title, cutscene, intro, recipient choice, and ending |
| `scripts/wheel/` | Tarot wheel, rings, and stargazing |
| `scripts/dream/` | Dream scene and its clickable clues |
| `scripts/potion/` | Potion-brewing minigame |
| `scripts/ui/` | Dialogue box, arcana guide, and tutorial highlights |
| `shaders/` | Card background shader |
| `dialogue/` | Dialogue scripts |
| `assets/` | Art, audio, video, and fonts |
| `docs/` | Draft of the itch.io page text |
| `addons/` | Third-party Godot plugins |
| `export/web/` | Exported web build |
| `export/archive/` | Older test build |

## Status

This is the finished game jam version (game is INCOMPLETE). Further development has been cancelled.

## Credits

- **Soph:** programming, level design, additional art
- **Chole:** art

No generative AI was used to make this game.

### Music

From [Pixabay](https://pixabay.com/music/):

- "Piano-Piano Music" by [Pavel Bekirov](https://pixabay.com/users/paulyudin-27739282/)
- "Hopeful Love Piano – Romantic Loop" by [Dvir Silverstone](https://pixabay.com/users/sonican-38947841/)
- "Little Kids" by [Music Word](https://pixabay.com/users/musicword-39191707/)

### Sound effects

- Envelope by [freesound_community](https://pixabay.com/users/freesound_community-46691455/) (Pixabay)
- "Keyboard_Tactile_9" by [StavSounds](https://freesound.org/people/StavSounds/)
- "Singular Page Turn" by [Flem0527](https://freesound.org/people/Flem0527/sounds/630019/)
- "Shop Bell" by [NachtmahrTV](https://freesound.org/people/NachtmahrTV/sounds/556710/)
- "Water Droplet Echoed" by [Blankened](https://freesound.org/people/Blankened/sounds/612133/)
- "whoosh.soft" by [junggle](https://freesound.org/people/junggle/sounds/73263/)
- "Select Magic" by [DAN2008](https://freesound.org/people/DAN2008/sounds/848506/)
- "tv static from wtic in 1957" by [joedeshon](https://freesound.org/people/joedeshon/sounds/78074/)
- "Power Button on TV Remote" by [pfranzen](https://freesound.org/people/pfranzen/sounds/340453/)
- All other sound effects by [Kenney](https://kenney.nl/assets/ui-audio)

### Third-party components

- [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) by Nathan Hoad and contributors (MIT)
- [Godot Super-Wakatime](https://github.com/BudzioT/Godot_Super-Wakatime) by Bartosz Budnik and Fox Ellison-Taylor (MIT)
- Sniglet font; its license is in `assets/ui/fonts/Sniglet.zip`

## License

- **Code:** [MIT License](/LICENSE), copyright 2026 Mudpond Games.
- **Game assets:** the original art is licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), including where it appears in the web build. It is not covered by the MIT License.
- **Third-party music, sounds, plugins, and fonts:** these keep their own licenses, as credited above.
