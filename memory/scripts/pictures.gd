extends RefCounted
## Every photo on the cards. An id is "set/key", like "animals/koala": the file is
## assets/animals/koala.jpg. All of them are 4:3.

const ASPECT := 4.0 / 3.0
const ANIMALS := {
	"lion": "Lion", "tiger": "Tiger", "leopard": "Leopard", "snow_leopard": "Snow leopard", "cheetah": "Cheetah",
	"elephant": "Elephant", "giraffe": "Giraffe", "zebra": "Zebra", "rhino": "Rhinoceros", "hippo": "Hippopotamus",
	"fox": "Red fox", "wolf": "Wolf", "brown_bear": "Brown bear", "polar_bear": "Polar bear", "deer": "Red deer",
	"kangaroo": "Kangaroo", "koala": "Koala", "echidna": "Echidna", "wombat": "Wombat", "emu": "Emu", "camel": "Camel",
	"gorilla": "Gorilla", "orangutan": "Orangutan", "monkey": "Snow monkey", "otter": "Otter", "hedgehog": "Hedgehog",
	"frog": "Frog", "sea_turtle": "Sea turtle", "seal": "Seal", "dolphin": "Dolphin", "whale": "Humpback whale",
	"orca": "Orca", "penguin": "King penguin", "owl": "Barn owl", "eagle": "Bald eagle", "kingfisher": "Kingfisher",
	"kookaburra": "Kookaburra", "pelican": "Pelican", "swan": "Swan", "flamingo": "Flamingo", "peacock": "Peacock",
	"macaw": "Scarlet macaw", "lorikeet": "Rainbow lorikeet", "butterfly": "Monarch butterfly", "dragonfly": "Dragonfly",
	"bee": "Honey bee", "crab": "Crab", "crocodile": "Crocodile", "cow": "Friesian cow", "horse": "Horse",
	"goat": "Goat", "bat": "Fruit bat", "puffin": "Puffin", "meerkat": "Meerkat", "red_panda": "Red panda",
	"panda": "Giant panda"}
const PLACES := {
	"desert": "Desert", "beach": "Beach", "palms": "Palm beach", "farm": "Old barn", "reef": "Coral reef",
	"pond": "Lily pond", "savanna": "Savanna", "outback": "Uluru", "gum_forest": "Karri trees", "jungle": "Rainforest",
	"mountains": "Snowy peaks", "meadow": "Meadow", "cave": "Cave", "river": "River", "lighthouse": "Lighthouse",
	"volcano": "Volcano", "aurora": "Northern lights", "waterfall": "Waterfall", "city": "City at night",
	"vineyard": "Vineyard", "autumn": "Autumn trees", "canyon": "Grand Canyon", "blossom": "Cherry blossom",
	"island": "Island", "lake": "Mountain lake", "tulips": "Tulips", "lavender": "Lavender field", "fjord": "Fjord",
	"rice_terraces": "Rice terraces", "mist": "Misty morning", "bridge": "Covered bridge", "road": "Country road",
	"winter": "Winter forest", "cliffs": "Sea cliffs", "redwoods": "Redwoods", "canola": "Canola field",
	"geyser": "Geyser", "monument_valley": "Monument Valley", "fishing_village": "Fishing village",
	"hay_bales": "Hay bales"}
const LANDMARKS := {
	"opera_house": "Sydney Opera House", "harbour_bridge": "Sydney Harbour Bridge", "eiffel": "Eiffel Tower",
	"colosseum": "Colosseum", "taj_mahal": "Taj Mahal", "big_ben": "Big Ben", "liberty": "Statue of Liberty",
	"golden_gate": "Golden Gate Bridge", "stonehenge": "Stonehenge", "machu_picchu": "Machu Picchu",
	"great_wall": "Great Wall of China", "pyramids": "Pyramids of Giza", "petra": "Petra",
	"pisa": "Leaning Tower of Pisa", "sagrada": "Sagrada Família", "acropolis": "Acropolis", "angkor": "Angkor Wat",
	"redeemer": "Christ the Redeemer", "brandenburg": "Brandenburg Gate", "burj": "Burj Khalifa",
	"tower_bridge": "Tower Bridge", "neuschwanstein": "Neuschwanstein Castle", "st_basils": "St Basil's Cathedral",
	"hagia_sophia": "Hagia Sophia", "rushmore": "Mount Rushmore", "arc": "Arc de Triomphe",
	"space_needle": "Space Needle", "chichen": "Chichén Itzá", "moai": "Easter Island", "edinburgh": "Edinburgh Castle",
	"st_michel": "Mont-Saint-Michel", "trevi": "Trevi Fountain", "kinkakuji": "Golden Pavilion",
	"empire_state": "Empire State Building", "windsor": "Windsor Castle", "capitol": "US Capitol",
	"louvre": "Louvre Pyramid", "cn_tower": "CN Tower"}
const FLOWERS := {
	"rose": "Rose", "tulip": "Tulip", "sunflower": "Sunflower", "lavender": "Lavender", "daisy": "Daisy",
	"orchid": "Orchid", "waterlily": "Water lily", "iris": "Iris", "poppy": "Poppy", "hibiscus": "Hibiscus",
	"magnolia": "Magnolia", "camellia": "Camellia", "dahlia": "Dahlia", "peony": "Peony", "hydrangea": "Hydrangea",
	"bluebell": "Bluebell", "daffodil": "Daffodil", "lily": "Lily", "protea": "Protea", "waratah": "Waratah",
	"banksia": "Banksia", "grevillea": "Grevillea", "wattle": "Wattle", "frangipani": "Frangipani",
	"paradise": "Bird of paradise", "foxglove": "Foxglove", "anemone": "Anemone", "passion": "Passion flower",
	"crocus": "Crocus", "fuchsia": "Fuchsia", "snowdrop": "Snowdrop", "cornflower": "Cornflower",
	"agapanthus": "Agapanthus", "thistle": "Thistle", "clematis": "Clematis", "gerbera": "Gerbera",
	"bottlebrush": "Bottlebrush", "geranium": "Geranium", "marigold": "Marigold", "kangaroo_paw": "Kangaroo paw"}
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
## Who lives where, for Habitats. Each animal fits only one of these places.
const HOMES := [["camel", "desert"], ["crab", "beach"], ["cow", "farm"], ["sea_turtle", "reef"], ["frog", "pond"],
	["lion", "savanna"], ["kangaroo", "outback"], ["koala", "gum_forest"], ["orangutan", "jungle"], ["goat", "mountains"],
	["bee", "meadow"], ["bat", "cave"], ["otter", "river"], ["puffin", "cliffs"], ["deer", "autumn"]]

const SETS := {"animals": "Wildlife", "places": "Landscapes", "cars": "Classic cars", "landmarks": "Landmarks", "flowers": "Flowers"}
const NAMES := {"animals": ANIMALS, "places": PLACES, "landmarks": LANDMARKS, "flowers": FLOWERS}


static func ids(set_name: String) -> Array:
	if set_name == "cars":
		return CARS.keys().map(func(k): return "cars/" + k + "_1")
	return NAMES[set_name].keys().map(func(k): return set_name + "/" + k)


static func label(id: String) -> String:
	var key := id.get_file()
	return CARS[key.left(-2)] if id.begins_with("cars/") else NAMES[id.get_base_dir()][key]


## Kept once loaded: a canvas doesn't hold on to the textures it draws.
static var _loaded := {}


static func texture(id: String) -> Texture2D:
	if not _loaded.has(id):
		_loaded[id] = load("res://assets/%s.jpg" % id)
	return _loaded[id]
