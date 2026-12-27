# Soli Memory

Ten memory games for Mac and Windows, played with photographs of wildlife, landscapes,
landmarks, flowers and classic cars. No ads, no accounts, no network, no nagging. Built with **Godot 4.7.2**, as a
sibling of Soli in the same repository.

![The ten games](docs/home.png)

## Install on a Mac

Unzip the download and drag **Soli Memory** to Applications. It isn't notarized
by Apple, so the first time you open it macOS refuses: click **Done**, go to
**System Settings > Privacy & Security**, scroll down and click **Open
Anyway**. After that it opens normally.

## Install on Windows

Unzip the download and double-click **Soli Memory.exe**. It is a single file that needs no
installer, for 64-bit Windows 10 and 11. It isn't signed, so if Windows says it
protected your PC, click **More info**, then **Run anyway**.

## The games

| Game | How it plays |
| --- | --- |
| Pairs | Find two of the same |
| Habitats | Match each animal with the landscape it lives in |
| Car Spotter | Match two different photos of the same classic car model |
| Threes | Find three of the same in one turn |
| Shifting Cards | Pairs, but cards change places after a miss |
| Where Was It? | Study the cards, then find them face down |
| What's Missing? | One card is taken away. Which? |
| New Arrival | Spot the picture that wasn't there before |
| Grand Tour | Pick out the places you visited, in order |
| In Sequence | Repeat a sequence that keeps growing |

Most games can use any of the five sets of photographs. Grand Tour visits
landmarks or landscapes. Every game has four levels, described when you
choose one. The five card games can be played by two people taking turns.

![Car Spotter](docs/cars.png)
![Where Was It?](docs/where.png)

## Made to be comfortable

- Large cards and text, with the name under each picture (optional).
- Studying is never timed: you say when you're ready.
- Missed cards can stay up until you click, for a little while, or briefly.
- The clock can be hidden. **Quick look** shows every card for a moment.
- Works with a mouse, or with the arrow keys and Space.

Personal bests are kept per game and level, and beating one brings fireworks.
Card games with a quick look, or with the cards shown first, don't count.

## Build and test

```
godot --headless --path memory --import
godot --headless --path memory -s res://tests/test_rules.gd
mkdir -p memory/builds
godot --headless --path memory --export-release macOS "builds/Soli Memory.zip"
godot --headless --path memory --export-release "Windows Desktop" "builds/Soli Memory.exe"
```

The packaged app can check itself by winning and losing every game with real
clicks: `"Soli Memory.app/Contents/MacOS/Soli Memory" -- --smoke-test --out=/tmp`.
GitHub Actions runs that on an Apple silicon Mac and on Windows for each pull request.

Photo sources are in [CREDITS.md](CREDITS.md).
