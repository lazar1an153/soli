extends RefCounted

## Pixel art and copy for Soli Modern Edition™. Every product, company and
## currency here is invented. Nothing is for sale. Sprites are 16x16 grids,
## one character per pixel, keyed to the palette below ("." is clear).

const PAL := {
	"k": Color8(31, 35, 51), "w": Color8(255, 252, 240), "g": Color8(176, 180, 190),
	"G": Color8(110, 114, 128), "r": Color8(214, 48, 64), "R": Color8(130, 24, 40),
	"y": Color8(255, 214, 40), "Y": Color8(186, 130, 20), "b": Color8(70, 140, 230),
	"B": Color8(36, 70, 150), "c": Color8(110, 230, 245), "p": Color8(240, 90, 190),
	"o": Color8(250, 140, 40), "n": Color8(150, 92, 52), "N": Color8(80, 46, 26),
	"e": Color8(90, 220, 80), "E": Color8(30, 130, 50),
}

const GEM_SMALL := [
	".kkkkk.",
	"kcwccbk",
	"kkkkkkk",
	".kcbBk.",
	"..kbk..",
	"...k...",
]

const HEART_SMALL := [
	".kk.kk.",
	"krrkrrk",
	"krwrrrk",
	".krrrk.",
	"..krk..",
	"...k...",
]

const STAR_SMALL := [
	"...k...",
	"..kyk..",
	"kkkyykk",
	".kyyyk.",
	".kykyk.",
	"kk...kk",
]

const SPRITES := {
	"air": [
		".....kkkkkk.....",
		"....kggggggk....",
		"....kkkkkkkk....",
		"...kbbbbbbbbk...",
		"...kbwbbbbbbk...",
		"...kbwccccbbk...",
		"...kbwcwwcbbk...",
		"...kbwcwwcbbk...",
		"...kbwccccbbk...",
		"...kbwbbbbbbk...",
		"...kbwbyybbbk...",
		"...kbwbyybbbk...",
		"...kbwbbbbbbk...",
		"...kBBBBBBBBk...",
		"....kggggggk....",
		".....kkkkkk.....",
	],
	"rock": [
		"......bbbb......",
		"....bb....bb....",
		"...b..bbbb..b...",
		".....b....b.....",
		".......bb.......",
		"................",
		".....kkkkkk.....",
		"...kkGgggGGkk...",
		"..kGgwgggggGGk..",
		".kGgggggGgggGGk.",
		".kGggGggggggGGk.",
		".kGgggggggGgGGk.",
		".kGGgggGggggGGk.",
		"..kGGGGGGGGGGk..",
		"...kkkkkkkkkk...",
		"................",
	],
	"spoon": [
		"................",
		"..........kkk...",
		".........kgggk..",
		"........kgwwggk.",
		"........kgwgggk.",
		"........kggggGk.",
		".........kgGGk..",
		"........kGkkk...",
		".......kGk......",
		"......kGk.......",
		".....kGk........",
		"....kGk.........",
		"...kGk..........",
		"..kGk...........",
		"..kk............",
		"................",
	],
	"sock": [
		"....kkkkkk......",
		"....kwwwwk......",
		"....krrrrk......",
		"....kwwwwk......",
		"....krrrrk......",
		"....kwwwwk......",
		"....kwwwwk......",
		"....kwwwwk......",
		"....kwwwwwk.....",
		"....kwwwwwwkk...",
		"...kwwwwwwwwwk..",
		"...kwwwwwwwwwwk.",
		"...krrwwwwwwrrk.",
		"....krrrrrrrrk..",
		".....kkkkkkkk...",
		"................",
	],
	"ice": [
		"................",
		"....kkkkkkkk....",
		"...kwwccccwck...",
		"..kkkkkkkkkcck..",
		"..kwcccccckcck..",
		"..kwcwccccbcck..",
		"..kcccccccbcck..",
		"..kcccccccbcbk..",
		"..kccccccbbck...",
		"..kbbbbbbbbk....",
		"..kkkkkkkkk.....",
		"...o..o..o......",
		"..oyo.oyooyo....",
		"..oyroyyroyo....",
		".rryrryyrryrr...",
		"................",
	],
	"toaster": [
		".....kkk.kkk....",
		"...kkwwwkwwwkk..",
		"..kwwwwwwwwwwwk.",
		"..kbwwwwwwwwwbk.",
		"...kkkkkkkkkkk..",
		".......k.k......",
		"..kkkkkkkkkkkk..",
		".kgggnnggnnggGk.",
		".kgwgNNggNNggGk.",
		".kgwggggggggGGkk",
		".kgwggggggggGGkG",
		".kgggggggggyGGkk",
		".kgggggggggggGk.",
		".kGGGGGGGGGGGGk.",
		"..kk.......kk...",
		"................",
	],
	"brick": [
		"................",
		"................",
		"................",
		"................",
		".kkkkkkkkkkkkkk.",
		".koooooooooooRk.",
		".korrrrrrrrrrRk.",
		".korrrrrrrrrrRk.",
		".korrnrrrrnrrRk.",
		".korrrrrrrrrrRk.",
		".krrrrrrrrrrRRk.",
		".kRRRRRRRRRRRRk.",
		".kkkkkkkkkkkkkk.",
		"................",
		"................",
		"................",
	],
	"hat": [
		"................",
		"................",
		"....kkkkkkkk....",
		"....kNNNNNNk....",
		"....kNnNNNNk....",
		"....kNnNNNNk....",
		"....kNnNNNNk....",
		"....krrrrrrk....",
		"....kNNNNNNk....",
		".kkkkkkkkkkkkkk.",
		".kNNNNNNNNNNNNk.",
		"..kkkkkkkkkkkk..",
		"........k.......",
		"........kk......",
		"........kwk.....",
		"........kwwk....",
	],
	"gem": [
		"................",
		"................",
		"....kkkkkkkk....",
		"...kwccccbbbk...",
		"..kwwccccbbbBk..",
		".kkkkkkkkkkkkkk.",
		".kwcccccbbbbbBk.",
		"..kwccccbbbbBk..",
		"...kwcccbbbBk...",
		"....kwccbbBk....",
		".....kwcbBk.....",
		"......kwBk......",
		".......kk.......",
		"................",
		"................",
		"................",
	],
	"crate": [
		"................",
		"..kkkkkkkkkkkk..",
		"..knnnnnnnnnnk..",
		"..kNNNNyyNNNNk..",
		"..kkkkkyykkkkk..",
		"..knnnkyyknnnk..",
		"..knnnnyynnnnk..",
		"..knnnkkkknnnk..",
		"..knnnkwwknnnk..",
		"..knnnkkkknnnk..",
		"..knnnnyynnnnk..",
		"..knnnnyynnnnk..",
		"..kNNNNyyNNNNk..",
		"..kkkkkkkkkkkk..",
		"................",
		"................",
	],
	"trophy": [
		"................",
		"..kkkkkkkkkkkk..",
		".kykyyyyyyyyYkyk",
		".ky.kwyyyyyYk.yk",
		"..k.kwyyyyyYk.k.",
		"...kkwyyyyyYkk..",
		".....kyyyyYk....",
		"......kyyYk.....",
		".......kYk......",
		".......kYk......",
		"......kyyYk.....",
		".....kkkkkkk....",
		".....kNNNNNk....",
		".....kNyyyNk....",
		"....kkkkkkkkk...",
		"................",
	],
}

## Invented products only. [sprite, name, pitch, price]
const ADS := [
	["air", "PREMIUM AIR(TM)", "Now with 12% more nothing.\nBreathe like a winner.",
		"$29.99 / MONTH"],
	["rock", "SMART ROCK PRO", "It's a rock. With Wi-Fi.\nRequires an app, an account and a firmware update.",
		"$149 + ROCK PLAN"],
	["spoon", "SPOON+", "Subscription cutlery.\nYour first scoop is free.", "$4.99 / SCOOP"],
	["sock", "ONE (1) SOCK TOKEN", "Own the receipt for a picture of a sock.\nFeet sold separately.",
		"0.8 BLOCKBUX"],
	["ice", "HEATED ICE CUBES", "Ice that is never cold.\nFinally.", "$19.99 / TRAY"],
	["toaster", "CLOUD TOASTER", "Toast in the cloud. Bread sold separately.\nStops working when your internet does.",
		"$249 + $9 / MONTH"],
	["brick", "ONE BRICK", "Industry-leading brick.\n4.9 stars from 2 bricks.", "WAS $90  NOW $89.99"],
	["hat", "CURSOR HAT", "A tiny hat for your mouse pointer.\nYou deserve this.", "$12.99 PER HAT"],
	["gem", "JEWEL KINGDOM LEGENDS 7", "Your aunt keeps inviting you.\n14,000 levels of nearly winning.",
		"FREE*   *NOT FREE"],
	["crate", "MYSTERY BOX OF BOXES", "Each box contains a smaller box.\nCollect them all.",
		"$7.99 / BOX"],
]

const BANNERS := [
	["air", "PREMIUM AIR(TM): 12% more nothing. Subscribe today!"],
	["rock", "SMART ROCK PRO: the rock that needs updates."],
	["spoon", "SPOON+: your first scoop is free!"],
	["ice", "HEATED ICE: finally, warm ice."],
	["hat", "CURSOR HAT: your pointer looks cold."],
	["toaster", "CLOUD TOASTER: toast, but online."],
	["gem", "LOCAL SINGLES want to play solitaire near you."],
	["brick", "DOCTORS HATE THIS ONE BRICK."],
	["sock", "SOCK TOKEN: the sock of the future, today."],
	["crate", "YOU ARE THE 1,000,000TH PLAYER! (you are not)"],
]

const SHOP := [
	["PINCH OF GEMZ", 10, "$1.99", ""],
	["POUCH OF GEMZ", 60, "$9.99", "MOST POPULAR"],
	["WHEELBARROW OF GEMZ", 400, "$49.99", "BEST VALUE*"],
	["GEM MOON", 9999, "$999.99", "FOR WHALES"],
]

const LOOT := [
	["Lint", "LEGENDARY"], ["A single grey pixel", "RARE"], ["Emote: polite nod", "EPIC"],
	["A coupon for 1% off nothing", "COMMON"], ["Card back: beige", "MYTHIC"],
	["Half a Gem (rounded down)", "UNCOMMON"], ["Title: Has Played Cards", "RARE"],
	["The Ace of Spades, but sad", "EPIC"], ["A smaller crate (empty)", "COMMON"],
	["Bragging rights (non-transferable)", "LEGENDARY"],
]

const PASS_REWARDS := [
	"Emote: shrug", "+1 Gem", "A slightly greener felt (not applied)",
	"Title: Card Enjoyer", "Profile frame (you have no profile)", "+2 Gems",
	"The ability to see the timer (already free)", "Lint (Season 1 edition)",
	"Sticker: a picture of a sticker", "A certificate saying you finished the pass",
]


static func image(rows: Array, k := 1) -> Image:
	var h := rows.size()
	var w: int = (rows[0] as String).length()
	var img := Image.create(w * k, h * k, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row: String = rows[y]
		for x in mini(w, row.length()):
			var ch := row[x]
			if PAL.has(ch):
				img.fill_rect(Rect2i(x * k, y * k, k, k), PAL[ch])
	return img


static func texture(rows: Array, k := 1) -> ImageTexture:
	return ImageTexture.create_from_image(image(rows, k))
