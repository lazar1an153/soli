extends RefCounted
## The ten games: what they're called, how they're explained, how hard each level is.

const LEVELS := ["Easy", "Medium", "Hard", "Expert"]
const CARD_GAMES := ["pairs", "threes", "wander", "homes", "cars"]
const ORDER := ["pairs", "homes", "cars", "threes", "wander", "hide", "gone", "arrival", "trip", "follow"]
const ALL_SETS := ["animals", "places", "cars", "landmarks", "flowers"]

## sizes: cards on the table at each level, or pictures at the start.
const INFO := {
	"pairs": {"name": "Pairs", "short": "Find two of the same", "sets": ALL_SETS, "sizes": [12, 20, 30, 42],
		"about": "The classic. Turn over two cards at a time and find the ones that match.",
		"levels": ["12 cards", "20 cards", "30 cards", "42 cards"]},
	"homes": {"name": "Habitats", "short": "Match animal to landscape", "sets": [], "sizes": [12, 16, 20, 24],
		"about": "Match each animal with the landscape it lives in: the camel with the desert, the orangutan with the rainforest.",
		"levels": ["6 animals and their habitats", "8 animals and their habitats", "10 animals and their habitats", "12 animals and their habitats"]},
	"cars": {"name": "Car Spotter", "short": "Match classic car models", "sets": [], "sizes": [12, 20, 24, 36],
		"about": "Two different photos of the same model make a match, whatever the colour or the angle.",
		"levels": ["12 cards, with the model names on them", "20 cards, with the model names on them",
			"24 cards and no names: you have to know your cars", "36 cards and no names"]},
	"threes": {"name": "Threes", "short": "Find three of the same", "sets": ALL_SETS, "sizes": [12, 18, 27, 36],
		"about": "Like Pairs, but every picture is there three times and you need all three in one turn.",
		"levels": ["12 cards, 4 pictures", "18 cards, 6 pictures", "27 cards, 9 pictures", "36 cards, 12 pictures"]},
	"wander": {"name": "Shifting Cards", "short": "Pairs that change places", "sets": ALL_SETS, "sizes": [12, 16, 24, 30],
		"about": "Pairs, except that cards change places after a miss. Watch where they go.",
		"levels": ["12 cards. Two swap after every second miss", "16 cards. Two swap after every miss",
			"24 cards. Four move after every miss", "30 cards. Six move after every miss"]},
	"hide": {"name": "Where Was It?", "short": "Find each card face down", "sets": ALL_SETS, "sizes": [3, 4, 6, 7], "rounds": 8,
		"about": "Study the cards for as long as you like. Once they are face down, find the ones you're asked for.",
		"levels": ["Starts with 3 cards", "Starts with 4 cards", "Starts with 6, and two change places face down", "Starts with 7, and four change places face down"]},
	"gone": {"name": "What's Missing?", "short": "One card is taken away", "sets": ALL_SETS, "sizes": [3, 4, 6, 7], "rounds": 8,
		"about": "Study the cards. They are turned over, one is taken away, and you say which it was.",
		"levels": ["Starts with 3 cards, 3 to choose from", "Starts with 4 cards, 4 to choose from",
			"Starts with 6 cards, shuffled before they return", "Starts with 7 cards, shuffled, with 8 to choose from"]},
	"arrival": {"name": "New Arrival", "short": "Spot the new picture", "sets": ALL_SETS, "sizes": [3, 5, 8, 12], "rounds": 12,
		"about": "The pictures are shuffled and a new one joins them each time. Pick the new one.",
		"levels": ["Starts with 3 pictures", "Starts with 5 pictures", "Starts with 8 pictures", "Starts with 12 pictures"]},
	"trip": {"name": "Grand Tour", "short": "Retrace your journey in order", "sets": ["landmarks", "places"], "sizes": [2, 3, 4, 5], "rounds": 8,
		"about": "Visit a series of places at your own pace, then pick them out in the order you saw them.",
		"levels": ["Starts with 2 stops", "Starts with 3 stops, plus one place you never saw",
			"Starts with 4 stops, plus two you never saw", "Starts with 5 stops, plus four you never saw"]},
	"follow": {"name": "In Sequence", "short": "Repeat a growing sequence", "sets": ALL_SETS, "sizes": [4, 6, 9, 12], "rounds": 15,
		"about": "The cards light up one after another, each with its own note. Repeat the sequence, which grows by one each round.",
		"levels": ["4 cards, slowly", "6 cards", "9 cards", "12 cards, quickly"]},
}


static func is_cards(mode: String) -> bool:
	return CARD_GAMES.has(mode)


## The set to play with: the one asked for, unless this game doesn't have it.
static func set_for(mode: String, wanted: String) -> String:
	var sets: Array = INFO[mode].sets
	return wanted if sets.is_empty() or sets.has(wanted) else sets[0]
