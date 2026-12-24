# Soli Memory

Ten memory games for the Mac, with animals, landscapes and classic cars. No
ads, no accounts, no network, no nagging. Built with **Godot 4.7.2**, as a
sibling of Soli in the same repository.

![The ten games](docs/home.png)

## Install on a Mac

Unzip the download and drag **Soli Memory** to Applications. It isn't notarized
by Apple, so the first time you open it macOS refuses: click **Done**, go to
**System Settings > Privacy & Security**, scroll down and click **Open
Anyway**. After that it opens normally.

## The games

| Game | How it plays |
| --- | --- |
| Pairs | Find two of the same |
| Animal Homes | Match each animal with the landscape it lives in |
| Car Spotter | Match two different photos of the same classic car model |
| Threes | Find three of the same in one turn |
| Wandering Cards | Pairs, but cards change places after a miss |
| Hide and Seek | Remember which bush each animal is behind |
| Who Left? | One animal slips away in the night. Which? |
| New Arrival | Spot the picture that wasn't there before |
| Road Trip | Pick out the places you visited, in order |
| Follow the Animals | Play back a tune that keeps growing |

Pairs, Threes, Wandering Cards and New Arrival can use animals, landscapes,
classic cars, food or things. Every game has four levels, described when you
choose one. The five card games can be played by two people taking turns.

![Car Spotter](docs/cars.png)
![Hide and Seek](docs/hide.png)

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
```

The packaged app can check itself by winning and losing every game with real
clicks: `"Soli Memory.app/Contents/MacOS/Soli Memory" -- --smoke-test --out=/tmp`.
GitHub Actions runs that on an Apple silicon Mac for each pull request.

Art and photo sources are in [CREDITS.md](CREDITS.md).
