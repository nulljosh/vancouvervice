extends RefCounted
## Joke names for the real chains and bank towers on the map. The map is OpenStreetMap, so its shops carry real brands;
## the game changes them as each map is read (main.read_map) and the map files stay true. Streets, parks, stations and
## one-off local shops keep their names. Running it twice changes nothing, because no joke is itself in the list.

## Chains: the name alone, or with more after it ("Starbucks Reserve", "TD Canada Trust").
const CHAINS := {
	"starbucks": "Fourbucks", "tim hortons": "Tim Shortons", "blenz coffee": "Blandz Coffee", "waves coffee": "Ripples Coffee", "jj bean": "JJ Been",
	"mcdonald's": "McDoogal's", "a&w": "B&W Burgers", "burger king": "Burger Regent", "kfc": "Lucky Clucky", "popeyes": "Bluto's Chicken",
	"subway": "Underpass Subs", "quiznos": "Quizknows", "pizza hut": "Pizza Shed", "domino's": "Checkers Pizza", "papa john's": "Uncle Jim's Pizza", "pizza pizza": "Pizza Again",
	"freshslice": "Staleslice", "panago": "Panagone", "boston pizza": "Moncton Pizza", "dairy queen": "Dairy Duchess", "taco bell": "Taco Gong", "chipotle": "Chipolte", "quesada": "Que Sadder",
	"white spot": "Beige Spot", "denny's": "Lenny's", "earls": "Dukes", "cactus club": "Fern Club", "the keg": "The Barrel", "browns socialhouse": "Beiges Antisocialhouse",
	"fatburger": "Phatburger", "booster juice": "Blender Debt", "jugo juice": "Juice Juice", "orange julius": "Orange Brutus", "freshii": "Leafii", "nando's": "Fernando's", "jollibee": "Merriwasp",
	"7-eleven": "6-Twelve", "circle k": "Square J", "on the run": "On the Lam",
	"save-on-foods": "Spend-On-Foods", "safeway": "Riskway", "whole foods": "Whole Paycheque", "no frills": "Some Frills", "loblaws": "Robblaws", "iga": "AGI", "urban fare": "Urban Unfair",
	"walmart": "Wallet Mart", "costco": "Bulkco", "canadian tire": "Canadian Tired", "the home depot": "The House Depot", "home depot": "The House Depot", "home hardware": "Home Hardwhere",
	"best buy": "Okay Buy", "ikea": "Ikeep", "dollarama": "Five Dollarama", "dollar tree": "Dollar Shrub", "winners": "Runners-Up", "michaels": "Kevins", "petsmart": "PetSmug", "memory express": "Amnesia Express",
	"shoppers drug mart": "Shoplifters Drug Mart", "london drugs": "Glasgow Drugs", "rexall": "Wrecksall", "pharmasave": "Pharmaspend",
	"lululemon": "Lululemonade", "aritzia": "Aritzy", "arc'teryx": "Arc'terribly Expensive", "roots": "Stumps", "sephora": "Semaphora", "old navy": "Old Army", "banana republic": "Plantain Monarchy",
	"nike": "Mike", "lush": "Slosh", "l'occitane": "L'Expensitane", "sunglass hut": "Sunglass Shack", "holt renfrew": "Bolt Renfrew", "nordstrom": "Norstorm", "aesop": "Fable", "bath & body works": "Bath & Body Might",
	"rbc": "Royal Bunk", "royal bank": "Royal Bunk", "scotiabank": "Scotchabank", "td canada trust": "ID Canada Mistrust", "bmo": "B-Moan", "cibc": "CIB See Ya", "hsbc": "HS Bye C", "national bank": "Notional Bank",
	"coast capital": "Coastal Capitol", "prospera": "Austera Credit Union", "money mart": "Money Gone", "cash money": "Cash Monkey",
	"telus": "Don't Telus", "fido": "Rover Mobile", "freedom mobile": "Freedumb Mobile", "chatr": "Muttr", "virgin plus": "Prude Minus", "koodo": "Judo Mobile",
	"petro-canada": "Petro-Panada", "chevron": "Shoveron", "esso": "Lesso", "husky": "Chihuahua Gas", "apple store": "Orchard Store", "microsoft": "Macrohard", "tesla": "Wattson",
	"the ups store": "The Oops Store", "sleep country": "Nap Country", "great clips": "Okay Clips", "the medicine shoppe": "The Medicine Shoppppe", "nespresso": "Nesexpresso", "cineplex": "Cineperplexed",
	"toyota": "Toyoda't", "lotto centre": "Losing Ticket Centre", "church of scientology": "Community Reading Room", "hyatt": "Buyatt", "marriott": "Married It", "fairmont pacific rim": "Unfairmont", "fairmont waterfront": "Unfairmont", "fairmont hotel": "Unfairmont", "best western": "Fairly Good Western",
}
## Names too common to match with more after them ("Bell Street Cafe" is somebody's cafe).
const ALONE := {
	"td": "ID Bank", "bell": "Dumbbell", "rogers": "Todgers", "shell": "Smell", "shell select": "Smell Select", "indigo": "Mauve Books", "the source": "The Sauce", "joey": "Kanga", "lids": "Caps Lock",
	"clearly": "Vaguely", "showcase": "As Seen On Kijiji", "tractor": "Combine", "saje": "Oregano", "wendy's": "Brenda's", "vancity": "Vanpity",
}
const TOWERS := {
	"royal bank tower": "Royal Bunk Tower", "scotia tower": "Scotcha Tower", "td tower": "ID Tower", "rogers arena": "Todgers Arena", "rogers tower": "Todgers Tower", "telus garden": "Don't Telus Garden", "telus house": "Don't Telus House",
	"deloitte summit": "Delight Summit", "manulife place": "Womanulife Place", "sun life plaza": "Moon Life Plaza", "crown life plaza": "Clown Life Plaza", "guinness tower": "Thickness Tower", "molson hotel": "Lager Hotel",
	"granville square/pwc place": "Granville Square", "pwc place": "PDF Place", "lululemon athletica": "Lululemonade", "the bay building": "The Cove Building", "mnp tower": "MVP Tower",
	"delta hotels vancouver downtown suites": "Gamma Hotels", "sandman suites vancouver on davie": "Sandperson Suites", "waterfront station": "Waterfront Station",
}

static func shop(name: String) -> String:
	var k := name.strip_edges().to_lower().replace("’", "'")
	if ALONE.has(k): return ALONE[k]
	if CHAINS.has(k): return CHAINS[k]
	var cut := k.rfind(" ")  # "starbucks reserve bar": try the first two words, then the first
	while cut > 0:
		k = k.substr(0, cut)
		if CHAINS.has(k): return CHAINS[k]
		cut = k.rfind(" ")
	return name

static func tower(name: String) -> String:
	var k := name.split(" - ")[0].strip_edges().to_lower().replace("’", "'")  # the wall shows what is before the dash (city.gd)
	return TOWERS[k] if TOWERS.has(k) else shop(name)

static func rename(d: Dictionary) -> void:
	for p in d.get("pois", []):
		if p.size() > 3: p[3] = shop(str(p[3]))
	for b in d.get("buildings", []):
		if b is Dictionary and str(b.get("n", "")) != "": b.n = tower(str(b.n))
