extends RefCounted
## Tile positions for every board. Coordinates are in half tiles, so tiles can
## sit across the seam between two others: Vector3i(x, y, layer), where a tile
## covers x..x+2 and y..y+2.

## Each layout is a list of blocks: [layer, x, y, columns, rows].
const LAYOUTS := {
	"courtyard": {
		"name": "Courtyard", "stars": 1,
		"about": "A small open square with low corner stacks. Lots of tiles are free from the start.",
		"blocks": [[0, 0, 0, 10, 2], [0, 0, 8, 10, 2], [0, 0, 4, 2, 2], [0, 16, 4, 2, 2], [0, 8, 4, 2, 2],
			[1, 0, 0, 2, 2], [1, 16, 0, 2, 2], [1, 0, 8, 2, 2], [1, 16, 8, 2, 2], [1, 8, 4, 2, 2]],
	},
	"four_winds": {
		"name": "Four Winds", "stars": 1,
		"about": "Four separate little hills. Work on several at once so you never run out of matches.",
		"blocks": [[0, 0, 0, 4, 4], [1, 1, 2, 3, 2], [2, 2, 3, 2, 1],
			[0, 10, 0, 4, 4], [1, 11, 2, 3, 2], [2, 12, 3, 2, 1],
			[0, 0, 10, 4, 4], [1, 1, 12, 3, 2], [2, 2, 13, 2, 1],
			[0, 10, 10, 4, 4], [1, 11, 12, 3, 2], [2, 12, 13, 2, 1]],
	},
	"butterfly": {
		"name": "Butterfly", "stars": 2,
		"about": "Two stacked wings joined by a slim body. The tall middle of each wing hides the most.",
		"blocks": [[0, 0, 0, 4, 8], [1, 1, 2, 3, 6], [2, 2, 4, 2, 4], [0, 8, 4, 1, 4],
			[0, 10, 0, 4, 8], [1, 11, 2, 3, 6], [2, 12, 4, 2, 4]],
	},
	"bridge": {
		"name": "Bridge", "stars": 2,
		"about": "Two heavy piers with a narrow deck. Clear the deck early to open the insides of the piers.",
		"blocks": [[0, 0, 0, 4, 6], [1, 0, 0, 4, 6], [2, 2, 4, 2, 2], [0, 8, 4, 4, 2],
			[0, 16, 0, 4, 6], [1, 16, 0, 4, 6], [2, 18, 4, 2, 2]],
	},
	"turtle": {
		"name": "Turtle", "stars": 3,
		"about": "The classic 144-tile board. One tile caps the shell and the long middle rows open last.",
		"blocks": [[0, 2, 0, 12, 1], [0, 6, 2, 8, 1], [0, 4, 4, 10, 1], [0, 2, 6, 12, 2], [0, 4, 10, 10, 1],
			[0, 6, 12, 8, 1], [0, 2, 14, 12, 1], [0, 0, 7, 1, 1], [0, 26, 7, 2, 1],
			[1, 8, 2, 6, 6], [2, 10, 4, 4, 4], [3, 12, 6, 2, 2], [4, 13, 7, 1, 1]],
	},
	"cross": {
		"name": "Cross", "stars": 3,
		"about": "Four arms rising to a long ridge. The ridge has to come down before the arms help you.",
		"blocks": [[0, 0, 4, 12, 4], [0, 8, 0, 4, 2], [0, 8, 12, 4, 2], [1, 2, 6, 10, 2],
			[1, 10, 2, 2, 2], [1, 10, 10, 2, 2], [2, 4, 6, 8, 2], [3, 6, 6, 6, 2]],
	},
	"fortress": {
		"name": "Fortress", "stars": 5,
		"about": "Double-height walls with a tower on each corner. Tiles come off only at the breaches you make.",
		"blocks": [[0, 0, 0, 12, 2], [0, 0, 12, 12, 2], [0, 0, 4, 2, 4], [0, 20, 4, 2, 4],
			[1, 0, 0, 12, 2], [1, 0, 12, 12, 2], [1, 0, 4, 2, 4], [1, 20, 4, 2, 4],
			[2, 0, 0, 2, 2], [2, 20, 0, 2, 2], [2, 0, 12, 2, 2], [2, 20, 12, 2, 2]],
	},
	"pyramid": {
		"name": "Pyramid", "stars": 4,
		"about": "A solid pyramid with no gaps. Everything underneath stays locked until the top is peeled away.",
		"blocks": [[0, 0, 0, 10, 8], [1, 2, 3, 8, 5], [2, 4, 5, 6, 3], [3, 7, 6, 3, 2]],
	},
	"great_wall": {
		"name": "Great Wall", "stars": 5,
		"about": "Very long rows that open only from the two ends. One careless match can seal the middle.",
		"blocks": [[0, 0, 0, 18, 4], [1, 2, 1, 16, 3], [2, 6, 2, 12, 2]],
	},
	# Small boards that open the Blast levels.
	"petal": {"name": "Petal", "stars": 1, "about": "",
		"blocks": [[0, 0, 0, 4, 4], [1, 2, 1, 2, 3], [2, 2, 2, 2, 1]]},
	"hearth": {"name": "Hearth", "stars": 1, "about": "",
		"blocks": [[0, 0, 0, 6, 4], [1, 2, 0, 4, 4], [2, 4, 1, 2, 3], [3, 4, 3, 2, 1]]},
	"twins": {"name": "Twins", "stars": 1, "about": "",
		"blocks": [[0, 0, 0, 4, 4], [1, 1, 1, 3, 3], [2, 1, 2, 3, 1], [0, 10, 0, 4, 4], [1, 11, 1, 3, 3], [2, 11, 2, 3, 1]]},
	"lantern": {"name": "Lantern", "stars": 2, "about": "",
		"blocks": [[0, 4, 0, 4, 1], [0, 2, 2, 6, 1], [0, 0, 4, 8, 2], [0, 2, 8, 6, 1], [0, 4, 10, 4, 1],
			[1, 4, 2, 4, 4], [2, 5, 3, 3, 3], [3, 5, 5, 3, 1]]},
}
const BLAST_ORDER := ["petal", "hearth", "twins", "lantern", "courtyard", "four_winds", "butterfly", "bridge",
	"turtle", "cross", "pyramid", "fortress", "great_wall"]
const ORDER := ["courtyard", "four_winds", "butterfly", "bridge", "turtle", "cross", "pyramid", "fortress", "great_wall"]

## Flat grids for Four Rivers: columns x rows.
const GRIDS := {
	"small": {"name": "Stream", "stars": 1, "cols": 12, "rows": 6,
		"about": "A quick 72-tile grid. Paths around the outside are short."},
	"medium": {"name": "River", "stars": 3, "cols": 14, "rows": 8,
		"about": "112 tiles. You need to carve a way into the middle."},
	"large": {"name": "Delta", "stars": 4, "cols": 18, "rows": 8,
		"about": "The full 144-tile set. The centre stays closed for a long time."},
}
const GRID_ORDER := ["small", "medium", "large"]


static func slots(id: String) -> Array:
	var out: Array = []
	if GRIDS.has(id):
		for r in GRIDS[id].rows:
			for c in GRIDS[id].cols:
				out.append(Vector3i(c * 2, r * 2, 0))
		return out
	for b in LAYOUTS[id].blocks:
		for r in b[4]:
			for c in b[3]:
				out.append(Vector3i(b[1] + c * 2, b[2] + r * 2, b[0]))
	return out


static func info(id: String) -> Dictionary:
	return GRIDS[id] if GRIDS.has(id) else LAYOUTS[id]


## Board and dealing difficulty of a Blast level. Boards grow over the first
## levels and then come round in a fixed mixed-up order, with a hard one every
## fifth level and the hardest every tenth.
static func blast_level(n: int) -> Dictionary:
	var at := n - 1
	if at >= BLAST_ORDER.size():
		at = 3 + (n * 7 + n / 10 * 3) % (BLAST_ORDER.size() - 3)
	var level := 0 if n < 5 else 1
	if n % 10 == 0:
		level = 3
	elif n % 5 == 0:
		level = 2
	return {"layout": BLAST_ORDER[at], "level": level}
