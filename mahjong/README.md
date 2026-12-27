# Soli Mahjong

Mahjong solitaire for Mac and Windows. No ads, no accounts, no network, no nagging.
Built with **Godot 4.7.2**, as a sibling of Soli in the same repository.

![Turtle board](docs/turtle.png)

## Install on a Mac

One download runs on both Apple silicon and Intel Macs. Unzip it and drag
**Soli Mahjong** to Applications. It isn't notarized by Apple, so the first
time you open it macOS refuses: go to **System Settings > Privacy & Security**,
scroll down and click **Open Anyway**. After that it opens normally.

## Install on Windows

Unzip the download and double-click **Soli Mahjong.exe**. It is a single file that needs no
installer, for 64-bit Windows 10 and 11. It isn't signed, so if Windows says it
protected your PC, click **More info**, then **Run anyway**.

## Variants

| Variant | How it plays |
| --- | --- |
| Classic | Match two identical free tiles (Shanghai, or "mahjong solitaire") |
| Hidden Tiles | The same, but blocked tiles are face down |
| Triple Tray | Uncovered tiles go to a seven-space tray; three of a kind clear |
| Four Rivers | Shisen-Sho: connect pairs with a line that turns at most twice |
| Blast | Numbered levels: tap tiles into a four-space tray, where pairs clear |

![A Blast level](docs/blast.png)

Blast follows the rules of Mahjong Blast by Nebula Studio on the iPad, with our
own art, sounds and levels. Four waiting tiles without a pair lose the level.
Gold tiles blast up to three more pairs away. Every fifth level is harder and
every tenth harder still. 5 hints, 3 shuffles and unlimited undo per level.

Nine boards from Courtyard (72 tiles) to Great Wall (144), and three grids for
Four Rivers.

## Difficulty

Every deal can be won. The level decides how forgiving it is:

- **Easy**: matching sets open up together. Unlimited hints and shuffles.
- **Medium**: an ordinary deal. 5 hints, 2 shuffles.
- **Hard**: the least forgiving of several deals. 2 hints, 1 shuffle.
- **Expert**: the least forgiving of a dozen. No hints, shuffles or undo.

Triple Tray has no shuffle on any level. The New Game window describes each
choice, and the line under the board rates the deal in front of you by playing
it many times carelessly and reporting how often that works.

## Combos and score

In every variant a match scores 100 points times the combo. The combo grows
while matches come within five seconds of each other.

## Themes

Classic, Garden, Ocean, Blossom, Bakery and Midnight, each with its own tiles
and background. Pick one for Blast in its New Game window, and
one for the other modes in Options. Blast keeps its own.

## When victory is assured

The game looks for any sequence of moves that could still lose. When there is
none, it can finish the board for you. `Options > When victory is assured`
has **Finish for me**, **Ask me first** (the default) and **Let me play it
out**. In Blast a careless tap can always clog the tray, so there it steps in
near the end, once taking pairs one by one is sure to clear the rest. A click or Esc takes the board back.

## Records

Quickest game per variant, fastest win per board and level, longest winning
streak, biggest combo, high score and Blast level reached. Breaking one brings up a congratulations panel
and fireworks. Times count only without hints and shuffles.

## Build and test

```
godot --headless --path mahjong --import
godot --headless --path mahjong -s res://tests/test_rules.gd
godot --headless --path mahjong --export-release macOS "builds/Soli Mahjong.zip"
godot --headless --path mahjong --export-release "Windows Desktop" "builds/Soli Mahjong.exe"
```

The packaged app can check itself by playing every variant through the real
interface: `"Soli Mahjong.app/Contents/MacOS/Soli Mahjong" -- --smoke-test --out=/tmp`.
GitHub Actions runs that on an Apple silicon Mac and on Windows for each pull request. The app
also contains an Intel build, which is only lightly tested.

Art and sound sources are in [CREDITS.md](CREDITS.md).
