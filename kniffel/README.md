# Soli Kniffel

The German dice game for Mac and Windows, with boxes for one and two pairs, against the
computer, a friend, or on your own. No ads, no accounts, no network, no nagging.
Built with **Godot 4.7.2**, as a sibling of Soli in the same repository.

![Playing against the computer](docs/game.png)

## Install on a Mac

Unzip the download and drag **Soli Kniffel** to Applications. It isn't notarized
by Apple, so the first time you open it macOS refuses: click **Done**, go to
**System Settings > Privacy & Security**, scroll down and click **Open
Anyway**. After that it opens normally.

## Install on Windows

Unzip the download and double-click **Soli Kniffel.exe**. It is a single file that needs no
installer, for 64-bit Windows 10 and 11. It isn't signed, so if Windows says it
protected your PC, click **More info**, then **Run anyway**.

## The sheet

| Box | Points |
| --- | --- |
| 1er to 6er | The dice showing that number, added up |
| ab 63 Punkten | 35 extra for 63 or more in the six boxes above |
| 1 Paar | The highest pair, added up |
| 2 Paare | Two different pairs, added up |
| Dreierpasch, Viererpasch | All five dice, added up |
| Full House | 25 |
| Kleine Straße | 30 |
| Große Straße | 40 |
| 5 Gleiche | 50 |
| Chance | All five dice, added up |

A further 5 Gleiche after one that scored earns 50 extra and fits any free box for
that box's most points, as in the Kniffel rules. **House rules**, on the
new game panel, can make Dreierpasch and Viererpasch count only the matching dice, make
pairs count all five dice, and drop the bonus for further 5 Gleiche.

Finished games go on a sheet of six, like the printed block.

![A finished sheet](docs/sheet.png)

## Playing

Click **Throw**, click the dice to keep, throw again, then click a box. Pencil
numbers show what the dice would score. A box that would score nothing needs a
second click to cross it out. **Tip** shows the best move, but then the game
doesn't count for a record. Keys: Space throws, 1 to 6 keep the dice showing that
number, T gives a tip.

Options has two quicker throws: a short shake, or by hand without the cup.

The dice are thrown with real physics. Each starts at an evenly random angle, so
every number is equally likely, for you and for the computer.

## The computer

It uses a table of the points a perfect player can still expect from every possible
sheet (`tools/build_table.c`). **Hard** follows it and averages about 295 points;
**Medium** and **Easy** misjudge the odds and average about 250 and 210. No level throws
away a finished Full House, Große Straße or 5 Gleiche while its box is free.
Easy and Medium cross a box out only when that is the best move. It plays
for the most points and doesn't look at your score.

## Build and test

```
godot --headless --path kniffel --import
godot --headless --path kniffel -s res://tests/test_rules.gd
mkdir -p kniffel/builds
godot --headless --path kniffel --export-release macOS "builds/Soli Kniffel.zip"
godot --headless --path kniffel --export-release "Windows Desktop" "builds/Soli Kniffel.exe"
```

The packaged app can check itself by playing whole games with real clicks:
`"Soli Kniffel.app/Contents/MacOS/Soli Kniffel" -- --smoke-test --out=/tmp`.
GitHub Actions runs that on an Apple silicon Mac and on Windows for each pull request.

See [CREDITS.md](CREDITS.md).
