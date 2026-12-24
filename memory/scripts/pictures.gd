extends RefCounted
## Every picture on the cards. An id is "folder/file", like "pictures/koala".

const ANIMALS := ["koala", "kangaroo", "lion", "tiger", "elephant", "giraffe", "zebra", "panda", "fox", "frog",
	"penguin", "owl", "duck", "rabbit", "hedgehog", "turtle", "dolphin", "octopus", "crab", "butterfly", "ladybird",
	"parrot", "flamingo", "peacock", "camel", "cow", "pig", "horse", "monkey", "bat", "sloth", "otter", "snail",
	"whale", "fish", "goat", "bee", "beaver", "swan", "crocodile"]
const FOOD := ["apple", "banana", "grapes", "strawberry", "watermelon", "pineapple", "cherries", "lemon", "avocado",
	"carrot", "corn", "broccoli", "mushroom", "bread", "cheese", "pretzel", "pie", "cake", "ice_cream", "doughnut",
	"honey", "egg", "pizza", "sandwich", "tea", "popcorn", "croissant", "aubergine"]
const THINGS := ["guitar", "umbrella", "alarm_clock", "bicycle", "sailboat", "balloon", "key", "camera", "telescope",
	"kite", "trumpet", "violin", "teapot", "books", "train", "tractor", "rocket", "crown", "top_hat", "scissors",
	"football", "cricket", "hammer", "light_bulb", "gift", "drum", "anchor", "boot"]
## Where the file name isn't what we'd call it.
const NAMES := {"egg": "Fried egg", "tea": "Cup of tea", "football": "Soccer ball", "cricket": "Cricket bat", "aubergine": "Eggplant"}
const PLACES := {
	"desert": "Desert", "ice": "Antarctica", "beach": "Beach", "farm": "Farm", "reef": "Coral reef", "pond": "Lily pond",
	"savanna": "Savanna", "outback": "Outback", "gum_forest": "Gum trees", "jungle": "Jungle", "mountains": "Mountains",
	"meadow": "Meadow", "cave": "Cave", "river": "River", "lighthouse": "Lighthouse", "volcano": "Volcano",
	"aurora": "Northern lights", "waterfall": "Waterfall", "city": "City at night", "vineyard": "Vineyard",
	"autumn": "Autumn woods", "canyon": "Canyon", "blossom": "Cherry blossom", "island": "Island",
	"night_lake": "Moonlit lake", "snow_village": "Snowy village", "tulip_field": "Tulip field"}
## Two photos of each: cars/<key>_1 and cars/<key>_2.
const CARS := {
	"holden_fj": "Holden FJ", "holden_eh": "Holden EH", "holden_monaro": "Holden Monaro", "holden_torana": "Holden Torana",
	"kingswood": "Holden Kingswood", "falcon_gt": "Ford Falcon GT", "valiant_charger": "Valiant Charger", "mini": "Mini Cooper",
	"morris_minor": "Morris Minor", "beetle": "VW Beetle", "kombi": "VW Kombi", "mgb": "MGB GT", "e_type": "Jaguar E-Type",
	"mustang": "Ford Mustang", "corvette": "Chevrolet Corvette", "model_t": "Ford Model T", "citroen_2cv": "Citroën 2CV",
	"citroen_ds": "Citroën DS", "fiat_500": "Fiat 500", "delorean": "DeLorean", "bel_air": "Chevrolet Bel Air",
	"cadillac_1959": "1959 Cadillac", "porsche_356": "Porsche 356", "porsche_911": "Porsche 911", "land_rover": "Land Rover",
	"mercedes_300sl": "Mercedes 300 SL", "aston_db6": "Aston Martin DB6", "thunderbird": "Ford Thunderbird",
	"camaro": "Chevrolet Camaro", "dodge_charger": "Dodge Charger", "karmann_ghia": "VW Karmann Ghia", "trabant": "Trabant",
	"healey": "Austin-Healey", "isetta": "BMW Isetta", "datsun_240z": "Datsun 240Z", "countach": "Lamborghini Countach",
	"silver_cloud": "Rolls-Royce Silver Cloud", "cobra": "AC Cobra", "miura": "Lamborghini Miura", "ferrari_dino": "Ferrari Dino",
	"triumph_stag": "Triumph Stag", "triumph_tr6": "Triumph TR6", "volvo_p1800": "Volvo P1800", "lotus_europa": "Lotus Europa",
	"lotus_elan": "Lotus Elan", "trans_am": "Pontiac Trans Am"}
## Who lives where, for Animal Homes. Each animal fits only one of these places.
const HOMES := [["camel", "desert"], ["penguin", "ice"], ["crab", "beach"], ["cow", "farm"], ["fish", "reef"], ["frog", "pond"],
	["lion", "savanna"], ["kangaroo", "outback"], ["koala", "gum_forest"], ["monkey", "jungle"], ["goat", "mountains"],
	["bee", "meadow"], ["bat", "cave"], ["beaver", "river"]]

const SETS := {
	"animals": {"name": "Animals", "sample": "pictures/koala"},
	"places": {"name": "Landscapes", "sample": "scenes/lighthouse"},
	"cars": {"name": "Classic cars", "sample": "cars/mini_1"},
	"food": {"name": "Food", "sample": "pictures/strawberry"},
	"things": {"name": "Things", "sample": "pictures/guitar"},
}
const TINTS := [Color("ffe3d6"), Color("fff0c2"), Color("d8f0d6"), Color("d3ecf7"), Color("e6defa"), Color("fddfea")]


static func ids(set_name: String) -> Array:
	match set_name:
		"places": return PLACES.keys().map(func(k): return "scenes/" + k)
		"cars": return CARS.keys().map(func(k): return "cars/" + k + "_1")
		"food": return FOOD.map(func(k): return "pictures/" + k)
		"things": return THINGS.map(func(k): return "pictures/" + k)
	return ANIMALS.map(func(k): return "pictures/" + k)


static func label(id: String) -> String:
	var key := id.get_file()
	match id.get_base_dir():
		"scenes": return PLACES[key]
		"cars": return CARS[key.left(-2)]
	if NAMES.has(key):
		return NAMES[key]
	key = key.replace("_", " ")
	return key.left(1).to_upper() + key.substr(1)


## Kept once loaded: a canvas doesn't hold on to the textures it draws.
static var _loaded := {}


static func texture(id: String) -> Texture2D:
	if not _loaded.has(id):
		_loaded[id] = load("res://assets/%s.%s" % [id, "jpg" if id.begins_with("cars/") else "png"])
	return _loaded[id]


## Photos and scenes fill their card; the other pictures sit on a soft colour.
static func fills(id: String) -> bool:
	return not id.begins_with("pictures/")


static func tint(id: String) -> Color:
	return TINTS[absi(id.hash()) % TINTS.size()]


## Width of a set's pictures compared to their height.
static func aspect(set_name: String) -> float:
	return 4.0 / 3.0 if set_name == "cars" else 1.0
