# Soli

Classic Klondike solitaire, the way it used to be: one window, a green felt,
a deck of cards. No ads, no accounts, no daily challenges, no "rate us", no
nagging timers. Built with **Godot 4.7.2** (GDScript, Compatibility renderer),
so it runs the same on Windows and Linux, including older GPUs and integrated
graphics.

![Soli](docs/screenshot.png)

## Play

**Windows:** put `Godot_v4.7.2-stable_win64.exe` in this folder (or in
`tools\godot\`) and double-click `run_windows.bat`. Or open the folder in the
Godot editor and press F5.

**Linux:** `GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 ./run_linux.sh`

### Controls

| Action | How |
| --- | --- |
| Move cards | Drag them |
| Turn the deck | Click it, or press Space |
| Send a card home | Double-click it |
| Send everything that can go home | Right-click |
| Undo / redo | Ctrl+Z / Ctrl+Y, or Left / Right arrows |
| New game | F2 |
| Music on / off | M |

The **Options** menu has Draw One / Draw Three, Standard / Vegas / No scoring,
a timer toggle, auto-finish, four card backs, and a choice of look: Classic
or 16-bit Deluxe (the default). Settings are remembered.
Draw and scoring changes apply from the next deal (immediately if you haven't
moved yet). The timer pauses when the window loses focus.

## 16-bit Deluxe look

Soli uses the 16-bit Deluxe pixel art look by default: cream
cards with gold-framed court cards, a dithered felt with wooden rails, a
pixel font and a matching wood-and-gold skin for the menus, dialogs and the
Rewind Ribbon. The game is drawn at 426x286 and scaled up by a whole number
(3x in the default window), so every pixel stays square and sharp at any window
size. Like everything else, the art is built in code (`scripts/pixel_art.gd`);
there are no image files. `Options > Classic Look` switches to the original smooth look.

![Soli in the 16-bit Deluxe look](docs/screenshot-deluxe.png)

## Sound and music

Every sound is synthesized in code at startup (`scripts/audio.gd`) with
square, triangle and noise voices like an old sound chip, so there are no
audio files. Three original chiptune loops: **Green Felt**, **Vegas After
Dark** and **Shuffle Up**, each built by a small seeded composer over a
hand-picked chord progression. They're rendered on a background thread, so
the music starts a couple of seconds after launch. `Options` has Sound Effects
and Music toggles plus Next Tune, and M mutes music.

## The fresh bit: the Rewind Ribbon

The slider along the bottom is your whole game, one notch per move. Drag it
back to any earlier moment to see exactly where things went wrong, then play a
different move from there to branch off a new line (the old future is
dropped). It's undo turned into something you can scrub, and it pairs with
**deal numbers**: every deal has a number (`Game > Choose Deal Number...`), the
same number always gives the same cards on every machine, so you can replay a
tough one or send it to a friend.

## Build standalone executables

`export_presets.cfg` has **Windows Desktop** and **Linux** presets that embed
the game data into a single file. Install the 4.7.2 export templates once
(Editor > Manage Export Templates), then:

```
godot --headless --path . --export-release "Windows Desktop" builds/windows/Soli.exe
godot --headless --path . --export-release "Linux" builds/linux/Soli.x86_64
```

## Tests

The rules live in `scripts/klondike.gd` with no scene dependencies:

```
godot --headless --path . -s res://tests/test_rules.gd
```

## Art

Every card face, back and suit symbol is drawn in code (`scripts/card_art.gd`).
No images or assets from any other solitaire are used.
