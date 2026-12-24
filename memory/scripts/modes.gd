extends RefCounted
## The ten games: what they're called, how they're explained, how hard each level is.

const LEVELS := ["Easy", "Medium", "Hard", "Expert"]
const CARD_GAMES := ["pairs", "threes", "wander", "homes", "cars"]
const ORDER := ["pairs", "homes", "cars", "threes", "wander", "hide", "gone", "arrival", "trip", "follow"]
const ALL_SETS := ["animals", "places", "cars", "food", "things"]

## sizes: cards on the table at each level, or animals/places at the start.
const INFO := {
	"pairs": {"name": "Pairs", "short": "Find two of the same", "sets": ALL_SETS, "sizes": [12, 20, 30, 42],
		"about": "The classic. Turn over two cards at a time and find the ones that match.",
		"levels": ["12 cards", "20 cards", "30 cards", "42 cards"]},
	"homes": {"name": "Animal Homes", "short": "Match animals to where they live", "sets": [], "sizes": [12, 16, 20, 24],
		"about": "Match each animal with the landscape it lives in: the camel with the desert, the crab with the beach.",
		"levels": ["6 animals and their homes", "8 animals and their homes", "10 animals and their homes", "12 animals and their homes"]},
	"cars": {"name": "Car Spotter", "short": "Match classic car models", "sets": [], "sizes": [12, 20, 24, 36],
		"about": "Two different photos of the same model make a match, whatever the colour or the angle.",
		"levels": ["12 cards, with the model names on them", "20 cards, with the model names on them",
			"24 cards and no names: you have to know your cars", "36 cards and no names"]},
	"threes": {"name": "Threes", "short": "Find three of the same", "sets": ALL_SETS, "sizes": [12, 18, 27, 36],
		"about": "Like Pairs, but every picture is there three times and you need all three in one turn.",
		"levels": ["12 cards, 4 pictures", "18 cards, 6 pictures", "27 cards, 9 pictures", "36 cards, 12 pictures"]},
	"wander": {"name": "Wandering Cards", "short": "Pairs that won't sit still", "sets": ALL_SETS, "sizes": [12, 16, 24, 30],
		"about": "Pairs, except that cards change places after a miss. Watch where they go.",
		"levels": ["12 cards. Two swap after every second miss", "16 cards. Two swap after every miss",
			"24 cards. Four move after every miss", "30 cards. Six move after every miss"]},
	"hide": {"name": "Hide and Seek", "short": "Which bush is the animal behind?", "sets": [], "sizes": [3, 4, 6, 7], "rounds": 8,
		"about": "See where the animals are standing. When you're ready they hide, and you find the ones you're asked for.",
		"levels": ["Starts with 3 animals", "Starts with 4 animals", "Starts with 6, and two bushes swap places", "Starts with 7, and four bushes swap places"]},
	"gone": {"name": "Who Left?", "short": "One animal has wandered off", "sets": [], "sizes": [3, 4, 6, 7], "rounds": 8,
		"about": "Study the animals. Night falls, one slips away, and in the morning you say who is missing.",
		"levels": ["Starts with 3 animals, 3 to choose from", "Starts with 4 animals, 4 to choose from",
			"Starts with 6 animals, who move around in the night", "Starts with 7 animals, who move around, with 8 to choose from"]},
	"arrival": {"name": "New Arrival", "short": "Spot the one that wasn't there", "sets": ALL_SETS, "sizes": [3, 5, 8, 12], "rounds": 12,
		"about": "The pictures are shuffled and a new one joins them each time. Pick the newcomer.",
		"levels": ["Starts with 3 pictures", "Starts with 5 pictures", "Starts with 8 pictures", "Starts with 12 pictures"]},
	"trip": {"name": "Road Trip", "short": "Retrace your journey", "sets": [], "sizes": [2, 3, 4, 5], "rounds": 8,
		"about": "Visit a string of places at your own pace, then pick them out in the order you saw them.",
		"levels": ["Starts with 2 stops", "Starts with 3 stops, plus one place you never saw",
			"Starts with 4 stops, plus two you never saw", "Starts with 5 stops, plus four you never saw"]},
	"follow": {"name": "Follow the Animals", "short": "Repeat the tune they play", "sets": [], "sizes": [4, 6, 9, 12], "rounds": 15,
		"about": "The animals light up and play a tune that gets one note longer each round. Play it back.",
		"levels": ["4 animals, slowly", "6 animals", "9 animals", "12 animals, quickly"]},
}


static func is_cards(mode: String) -> bool:
	return CARD_GAMES.has(mode)
