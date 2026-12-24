# Credits and licences

The game code is part of this repository. The art and sounds below are other
people's work under open licences.

| What | Source | Licence | Changes |
| --- | --- | --- | --- |
| 3D tile (`assets/tiles/tile.obj`) | ["Mahjong"](https://sketchfab.com/3d-models/mahjong-a0d118ec8fa84e9ab556a10529ef7bbb) by [tsutomu.saito](https://sketchfab.com/tsutomu.saito) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | One tile taken from the full set, resized, its face re-mapped for new art |
| Tile faces (`assets/tiles/faces*.png`, `icon.png`) | [SVG Oblique illustrations of Mahjong tiles](https://commons.wikimedia.org/wiki/Category:SVG_Oblique_illustrations_of_Mahjong_tiles) by [Cangjie6](https://commons.wikimedia.org/wiki/User:Cangjie6) and others, via [perthmahjongsoc/mahjong-tiles-svg](https://github.com/perthmahjongsoc/mahjong-tiles-svg) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | Cropped to the face, laid out in an atlas, optional numbers and letters added, engraving map derived. These files stay under CC BY-SA 4.0 |
| Garden, Ocean and Bakery pictures (`assets/styles`) | [Noto Emoji](https://github.com/googlefonts/noto-emoji) 3D images by Google | [SIL OFL 1.1](assets/styles/OFL.txt) | Laid out in atlases on coloured faces |
| Midnight faces (`assets/styles/midnight.png`) | [riichi-mahjong-tiles](https://github.com/FluffyStuff/riichi-mahjong-tiles) by FluffyStuff, Black set | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Laid out in an atlas; flowers and seasons from Noto Emoji |
| Backgrounds (`assets/styles/*_table.jpg`) | Our own, drawn by `tools/build_styles.js` | | |
| Sounds (`assets/sounds`) | [Casino Audio](https://kenney.nl/assets/casino-audio) by Kenney, trimmed by [Jarajara](https://github.com/johnmorrisdotca/jarajara) | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Converted to Ogg Vorbis. `wrong`, `chime`, `callout`, `blast`, `fanfare` and `lose` are our own, made by `tools/build_assets.py` |
| Engine | [Godot Engine](https://godotengine.org/license) | MIT | None |

`tools/build_assets.py`, `tools/build_faces.js` and `tools/build_styles.js` rebuild the tile files from the originals.
