extends RefCounted
## Alla speltal på ett ställe. Samma värden som webbversionen (src/sim/balance.ts).

## Språk. Koden står på engelska, och `t()` slår upp texten i det valda språkets tabell.
## Text som saknas i tabellen visas på engelska. Spelläget och sparfilerna innehåller ingen översatt text.
const LANGS := {"sv": preload("res://scripts/sim/lang_sv.gd")}
const LANG_NAMES := {"en": "English", "sv": "Svenska"}
static var lang := "en"
static var _tab := {}
static var _back := {}

static func set_lang(l: String) -> void:
	lang = l if LANGS.has(l) else "en"
	_tab = LANGS[lang].T if LANGS.has(lang) else {}
	_back = {}

static func t(s: String) -> String:
	return _tab.get(s, s)

## Namn som spelet har hittat på (Plate line, Chore 3, Template 2) lagras på engelska och översätts här.
## Namn som spelaren har skrivit finns inte i tabellen och visas som de är.
## Äldre sparningar har svenska standardnamn: på engelska översätts de tillbaka.
const NAME_KEYS := ["Plate line", "Wire line", "Wafer line", "Motor line", "Motor pair", "Frame line", "Lens line", "Circuit board line",
	"Sensor line", "Servo line", "Probe line", "Laser line", "Pressure vessel line", "Navigator line", "Power module line", "Module", "Hall", "Chore %d", "Template %d"]

static func tname(s: String) -> String:
	var tab: Dictionary = _tab
	if lang == "en":
		if _back.is_empty():
			for k in NAME_KEYS:
				_back[LANGS.sv.T.get(k, k)] = k
		tab = _back
	if tab.has(s):
		return tab[s] if NAME_KEYS.has(s) or lang == "en" else s
	var i := s.rfind(" ")
	if i > 0 and s.substr(i + 1).is_valid_int():
		var k := s.substr(0, i) + " %d"
		if tab.has(k) and (NAME_KEYS.has(k) or lang == "en"):
			return tab[k] % int(s.substr(i + 1))
	return s

const TPS := 20
const TICKS_PER_MIN := TPS * 60
const BELT_STEP := 10 # ticks per ruta -> 120/min

const ITEMS := ["metall", "koppar", "kisel", "kol", "plat", "trad", "wafer", "folie", "grafit", "kolfiber", "stal",
	"motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul",
	"kristall", "lins", "laser", "navigator", "ved", "manlandare", "is", "savskott", "savbark", "harts", "drivcell",
	"bauxit", "litium", "aluminium", "batteri", "laddat", "kraftmodul"]
const RAW := ["metall", "koppar", "kisel", "kol", "kristall", "is", "bauxit", "litium"]
## Grupper som ryggsäcks- och lagerpanelerna visas i, så att en full ryggsäck går att läsa.
## Samma indelning i Q-panelen och i lager- och flakrutorna.
const ITEM_GROUPS := [
	["Raw materials", ["metall", "koppar", "kisel", "kol", "kristall", "is", "bauxit", "litium", "ved", "savskott", "savbark"]],
	["Materials", ["plat", "trad", "wafer", "stal", "aluminium", "kolfiber", "grafit", "folie", "lins", "harts"]],
	["Components", ["motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul", "laser", "navigator", "manlandare", "drivcell", "batteri", "laddat", "kraftmodul"]],
]
## Det som inte går att borra. Det bryts för hand eller av en lärling.
const HAND_ONLY := ["kristall"]

const ITEM_INFO := {
	"metall": {"name": "Metal", "color": Color("8a8f99")},
	"koppar": {"name": "Copper", "color": Color("c8743a")},
	"kisel": {"name": "Silicon", "color": Color("6d7fb0")},
	"plat": {"name": "Plate", "color": Color("c9d1dc")},
	"trad": {"name": "Wire", "color": Color("f0a050")},
	"wafer": {"name": "Wafer", "color": Color("8fb3ff")},
	"motor": {"name": "Motor", "color": Color("5cc489")},
	"ram": {"name": "Frame", "color": Color("b0b8c4")},
	"kretskort": {"name": "Circuit board", "color": Color("3fae5a")},
	"sensor": {"name": "Sensor", "color": Color("d65fd0")},
	"servo": {"name": "Servo", "color": Color("e0c640")},
	"sondmodul": {"name": "Probe module", "color": Color("ff6a6a")},
	"kol": {"name": "Coal", "color": Color("6e7480")},
	"folie": {"name": "Foil", "color": Color("e8a070")},
	"grafit": {"name": "Graphite", "color": Color("a0a6b0")},
	"kolfiber": {"name": "Carbon fibre", "color": Color("5b8296")},
	"stal": {"name": "Steel", "color": Color("6f9bd0")},
	"tryckkarl": {"name": "Pressure vessel", "color": Color("d8b04a")},
	"kristall": {"name": "Crystal", "color": Color("b47cff")},
	"lins": {"name": "Lens", "color": Color("9fe8ff")},
	"laser": {"name": "Laser", "color": Color("ff4f7a")},
	"navigator": {"name": "Navigator", "color": Color("ffd24a")},
	"ved": {"name": "Wood", "color": Color("b9824a")},
	"manlandare": {"name": "Moon lander", "color": Color("e8e2d0")},
	"is": {"name": "Ice", "color": Color("bfe6f5")},
	"savskott": {"name": "Sapling", "color": Color("7ed957")},
	"savbark": {"name": "Sap bark", "color": Color("c98a3c")},
	"harts": {"name": "Resin", "color": Color("f2b233")},
	"drivcell": {"name": "Fuel cell", "color": Color("3fc46a")},
	"bauxit": {"name": "Bauxite", "color": Color("e75732")},
	"litium": {"name": "Lithium", "color": Color("3ee6c4")},
	"aluminium": {"name": "Aluminium", "color": Color("c5eaf7")},
	"batteri": {"name": "Empty battery", "color": Color("eea74a")},
	"laddat": {"name": "Charged battery", "color": Color("6b8f4e")},
	"kraftmodul": {"name": "Power module", "color": Color("ffac4a")},
}

# vätskor. De går i rör, inte på band, och mäts i liter. Rör, tankar, pumpar och poster som hänger ihop
# delar på samma vätska, som elnätet delar på elen.
const FLUIDS := {
	"vatten": {"name": "Water", "color": Color("4aa8e8")},
	"rasav": {"name": "Raw sap", "color": Color("e0a030")},
	"biodrivmedel": {"name": "Biofuel", "color": Color("3fc46a")},
	"tjarharts": {"name": "Tar resin", "color": Color("9a4a22")},
	"naring": {"name": "Nutrient", "color": Color("b9f25a")},
}
const FLUID_PARTS := {
	"raffinaderi": {"name": "Aluminium refinery", "w": 3, "h": 3, "kw": 40, "machine": true, "own": true, "unlock": "aluminium",
		"cost": {"stal": 12, "plat": 10, "motor": 3}, "solid": {"bauxit": 4}, "ins": {"vatten": 2}, "outs": {}, "items": {"aluminium": 1}, "seconds": 4},
	"laddare": {"name": "Charger", "w": 2, "h": 2, "kw": 100, "machine": true, "own": true, "dry": true, "unlock": "batteri",
		"cost": {"aluminium": 6, "trad": 12, "kretskort": 2}, "solid": {"batteri": 1}, "ins": {}, "outs": {}, "items": {"laddat": 1}, "seconds": 20},
	"ror": {"name": "Pipe", "w": 1, "h": 1, "cap": 10, "cost": {"plat": 1}},
	"rorbro": {"name": "Pipe bridge", "w": 1, "h": 1, "cap": 10, "cost": {"plat": 4}},
	"tank": {"name": "Glass tank", "w": 2, "h": 2, "cap": 400, "cost": {"plat": 8, "stal": 4}},
	"pump": {"name": "Water pump", "w": 2, "h": 2, "cap": 20, "kw": 20, "cost": {"plat": 8, "stal": 4, "motor": 2}},
	"post": {"name": "Irrigator", "w": 1, "h": 1, "cap": 10, "cost": {"plat": 4, "trad": 2}},
	# skördaren sköter bäddarna runt sig: lärlingarna är sättet att komma igång, skördaren sättet att skala upp
	"skordare": {"name": "Harvester", "w": 2, "h": 2, "kw": 10, "machine": true, "harvest": true, "own": true, "unlock": "skordare",
		"cost": {"plat": 12, "stal": 4, "motor": 2}, "solid": {"savskott": 4}, "ins": {}, "outs": {}, "items": {"savbark": 3}, "seconds": 2},
	"extraktor": {"name": "Extractor", "w": 2, "h": 2, "kw": 10, "machine": true, "cost": {"plat": 12, "motor": 2},
		"solid": {"savbark": 4}, "ins": {}, "outs": {"rasav": 4}, "seconds": 4},
	"destillator": {"name": "Distiller", "w": 2, "h": 2, "kw": 10, "machine": true, "cost": {"plat": 12, "stal": 6},
		"solid": {}, "ins": {"rasav": 6}, "outs": {"biodrivmedel": 3}, "seconds": 6},
	# tappverket fyller tryckkärl med biodrivmedel: drivcellen är det Frostviken köper
	"tappverk": {"name": "Bottling plant", "w": 2, "h": 2, "kw": 10, "machine": true, "cost": {"plat": 12, "stal": 8, "motor": 2},
		"solid": {"tryckkarl": 1}, "ins": {"biodrivmedel": 6}, "outs": {}, "items": {"drivcell": 1}, "seconds": 6},
	"smaltare": {"name": "Ice melter", "w": 2, "h": 2, "kw": 10, "machine": true, "cost": {"plat": 10, "stal": 4},
		"solid": {"is": 1}, "ins": {}, "outs": {"vatten": 4}, "seconds": 2},
	# fraktionatorn ger tre vätskor på en gång, och står när någon av dem inte får plats
	"fraktionator": {"name": "Fractionator", "w": 3, "h": 2, "kw": 20, "machine": true, "unlock": "fraktion", "cost": {"plat": 20, "stal": 12, "kretskort": 4},
		"solid": {}, "ins": {"rasav": 6, "vatten": 4}, "outs": {"tjarharts": 2, "biodrivmedel": 3, "naring": 3}, "seconds": 6},
	"spjalkare": {"name": "Cracker", "w": 2, "h": 2, "kw": 10, "machine": true, "unlock": "fraktion", "cost": {"plat": 12, "stal": 8},
		"recipes": [
			{"solid": {}, "ins": {"tjarharts": 2, "vatten": 1}, "outs": {"biodrivmedel": 2}, "seconds": 4},
			{"solid": {}, "ins": {"biodrivmedel": 2, "vatten": 1}, "outs": {"naring": 2}, "seconds": 4},
			{"solid": {}, "ins": {"tjarharts": 2}, "outs": {}, "items": {"harts": 1}, "seconds": 3},
		]},
	"ventil": {"name": "Overflow valve", "w": 1, "h": 1, "valve": true, "unlock": "fraktion", "cost": {"stal": 2, "kretskort": 1}},
}
const VALVE_RATE := 5 # liter per sekund genom en ventil
const VALVE_MODES := [80, 50, 0] # släpper igenom det som ligger över så många procent av ingångsnätet; 0 är backventil
const NUTRIENT_FERT := 45 # så mycket bördighet ger en liter näring
const FLUID_OUT_CAP := 8 # så många färdiga varor ryms i en vätskemaskin
const PUMP_RATE := 1 # liter per sekund: 60 L/min
const HARVEST_RADIUS := 4 # så långt från skördaren sköts odlingsbäddar
const HARVEST_SECONDS := 2 # en bädd i taget, så här ofta
const HARVEST_OUT := 12 # så mycket bark ryms i skördaren innan den står
const POST_RADIUS := 5 # så långt från bevattnaren bevattnas odlingsbäddar
const WATER_FERT := 18 # så mycket bördighet ger en liter vatten
const POST_EVERY := 3 # bevattnaren ger varje bädd en liter var tredje sekund, så att en pump räcker till tre bäddar
const BIO_CAP := 10 # liter biodrivmedel i biokraftverkets egen tank

static func fluid_name(f) -> String:
	return t(FLUIDS[f].name) if f != null and FLUIDS.has(f) else "–"

const RECIPES := {
	"plat": {"inputs": {"metall": 1}, "output": "plat", "count": 1, "seconds": 2},
	"trad": {"inputs": {"koppar": 1}, "output": "trad", "count": 2, "seconds": 2},
	"wafer": {"inputs": {"kisel": 2}, "output": "wafer", "count": 1, "seconds": 4},
	"motor": {"inputs": {"plat": 1, "trad": 3}, "output": "motor", "count": 1, "seconds": 5},
	"ram": {"inputs": {"plat": 2}, "output": "ram", "count": 1, "seconds": 3},
	"kretskort": {"inputs": {"wafer": 1, "trad": 2}, "output": "kretskort", "count": 1, "seconds": 4},
	"sensor": {"inputs": {"kretskort": 1, "wafer": 1}, "output": "sensor", "count": 1, "seconds": 6},
	"servo": {"inputs": {"motor": 1, "kretskort": 1}, "output": "servo", "count": 1, "seconds": 6},
	"sondmodul": {"inputs": {"ram": 1, "servo": 2, "sensor": 1}, "output": "sondmodul", "count": 1, "seconds": 10},
	"kraftmodul": {"inputs": {"aluminium": 2, "kretskort": 1, "laddat": 1}, "output": "kraftmodul", "count": 1, "seconds": 12},
	# kolgrenen
	"folie": {"inputs": {"koppar": 1}, "output": "folie", "count": 1, "seconds": 2},
	"grafit": {"inputs": {"kol": 1}, "output": "grafit", "count": 1, "seconds": 2},
	"batteri": {"inputs": {"litium": 1, "grafit": 1, "koppar": 1}, "output": "batteri", "count": 1, "seconds": 5},
	"kolfiber": {"inputs": {"kol": 1}, "output": "kolfiber", "count": 1, "seconds": 3},
	"stal": {"inputs": {"metall": 2, "kol": 1}, "output": "stal", "count": 1, "seconds": 4},
	"tryckkarl": {"inputs": {"stal": 2, "kolfiber": 1}, "output": "tryckkarl", "count": 1, "seconds": 6},
	# optikgrenen: kristallen går inte att borra, den bärs fram av lärlingar
	"lins": {"inputs": {"kristall": 2}, "output": "lins", "count": 1, "seconds": 4},
	"laser": {"inputs": {"lins": 1, "kretskort": 1, "stal": 1}, "output": "laser", "count": 1, "seconds": 6},
	"navigator": {"inputs": {"laser": 1, "sensor": 1, "tryckkarl": 1}, "output": "navigator", "count": 1, "seconds": 10},
	# slutmonteringen står bara i en hall: det är här de två kundernas grenar möts
	"manlandare": {"inputs": {"sondmodul": 2, "navigator": 1, "ram": 4}, "output": "manlandare", "count": 1, "seconds": 30},
	# odlingen: barken skördas i odlingsbäddar. En del av den måste bli skott igen, annars dör odlingen ut.
	"savskott": {"inputs": {"savbark": 1}, "output": "savskott", "count": 2, "seconds": 2},
	"harts": {"inputs": {"savbark": 2}, "output": "harts", "count": 1, "seconds": 3},
	"kretskort_harts": {"inputs": {"wafer": 1, "harts": 1}, "output": "kretskort", "count": 1, "seconds": 4, "name": "Circuit board (resin)"},
	# ritningar (alternativa recept)
	"trad_folie": {"inputs": {"folie": 1}, "output": "trad", "count": 3, "seconds": 2, "name": "Wire from foil"},
	"servo_par": {"inputs": {"motor": 2, "kretskort": 1}, "output": "servo", "count": 2, "seconds": 6, "name": "Servo pair"},
	"motor_par": {"inputs": {"plat": 2, "trad": 6}, "output": "motor", "count": 2, "seconds": 5, "name": "Motor pair"},
	"motor_stal": {"inputs": {"stal": 1, "trad": 2}, "output": "motor", "count": 1, "seconds": 5, "name": "Motor (steel)"},
}

const MACHINES := {
	# Formarna är verb: `by_input` säger vad maskinen gör av varje råvara. `fixed` är utgångsläget.
	"press": {"name": "Press", "w": 1, "h": 1, "fixed": "plat", "cost": {"plat": 5},
		"by_input": {"metall": "plat", "koppar": "folie", "savbark": "harts"}},
	"dragverk": {"name": "Wire drawer", "w": 1, "h": 1, "fixed": "trad", "cost": {"plat": 4, "trad": 2},
		"by_input": {"koppar": "trad", "kol": "kolfiber", "folie": "trad_folie"}},
	"ugn": {"name": "Furnace", "w": 1, "h": 2, "fixed": "wafer", "cost": {"plat": 6, "trad": 4},
		"by_input": {"kisel": "wafer", "kol": "grafit"}},
	"smaltverk": {"name": "Smelter", "w": 2, "h": 2, "fixed": "stal", "cost": {"plat": 10, "trad": 4}},
	"plantskola": {"name": "Nursery", "w": 1, "h": 2, "fixed": "savskott", "cost": {"plat": 8, "ved": 6}},
	"slipverk": {"name": "Grinder", "w": 1, "h": 2, "fixed": "lins", "cost": {"plat": 10, "stal": 6, "kretskort": 4}},
	# hallens egen maskin: den går bara att ställa i en hall, bredvid containrarna
	"slutmontering": {"name": "Final assembly", "w": 4, "h": 4, "fixed": "manlandare", "hall_only": true,
		"cost": {"plat": 60, "stal": 40, "motor": 20, "kretskort": 10}},
	"montering": {"name": "Assembler", "w": 2, "h": 2, "fixed": "",
		"recipes": ["motor", "motor_par", "motor_stal", "ram", "kretskort", "kretskort_harts", "tryckkarl", "sensor", "servo", "servo_par", "sondmodul", "laser", "navigator", "batteri", "kraftmodul"], "cost": {"plat": 6, "trad": 6}},
}

const LOGISTICS_COST := {
	"belt": {"plat": 1},
	"drill": {"plat": 8, "trad": 4},
	"splitter": {"plat": 2},
	"sorter": {"plat": 2, "kretskort": 1},
	"bridge": {"plat": 4},
	"lager": {"plat": 6},
	"central": {"plat": 30, "stal": 12, "motor": 2},
	"matare": {"plat": 8, "motor": 1},
	"odling": {"plat": 8, "ved": 10},
	"rela": {"plat": 20, "stal": 10, "kretskort": 10, "trad": 20},
}
const FEEDER_CAP := 40
const DEPOT_RATES := [0, 1, 4, 6, 10, 12, 15, 20, 24, 30, 45, 60] # varor/min, 0 följer bandets fulla fart
const LAGER_SLOTS := 20 # platser i ett lager
const HUB_SLOTS := 100 # centrallager, två oberoende utgångar
## Så mycket av varje vara ryggsäcken rymmer. Det som redan ligger över taket får ligga kvar,
## men mer går inte att plocka upp. Lager, flak och bärare är till för resten.
const BAG_CAP := 200
const STACK := 20 # en bunt: så många av samma vara ryms på en plats
const HUB_CAP := HUB_SLOTS * STACK
const LAGER_CAP := LAGER_SLOTS * STACK # fullt lager med hela buntar

## Det som går att förädla för hand, i den ordning kön betas av. Värdet är vad som måste vara upplåst först.
const HAND_RECIPES := ["plat", "trad", "wafer", "folie", "grafit", "kolfiber", "stal", "savskott", "harts",
	"motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul", "lins", "laser", "navigator", "batteri"]
const HAND_NEEDS := {"savskott": "odling", "harts": "odling", "wafer": "ugn", "folie": "recipe:folie", "grafit": "kol", "kolfiber": "kol", "stal": "smaltverk",
	"motor": "recipe:motor", "ram": "recipe:ram", "kretskort": "recipe:kretskort", "tryckkarl": "recipe:tryckkarl",
	"sensor": "recipe:sensor", "servo": "recipe:servo", "sondmodul": "recipe:sondmodul",
	"lins": "slipverk", "laser": "recipe:laser", "navigator": "recipe:navigator", "batteri": "recipe:batteri"}

# el. Stolpar och kraftverk är noder i ett nät. Två noder hänger ihop om det är högst POWER_WIRE rutor
# mellan dem. En nod försörjer borrar och containrar som har någon ruta inom POWER_REACH rutor från noden.
# El är ett krav från den första förseglingen: utan el står borrar och containrar i världen still.
# Räcker elen inte går de saktare, i samma andel som elen räcker. Maskinerna på arbetsbänken drar ingen el.
const POWER := {
	"batteribank": {"name": "Battery bank", "w": 2, "h": 2, "kw": 120, "cost": {"aluminium": 8, "trad": 8, "kretskort": 2}, "fuel_ticks": 15 * TPS},
	"pole": {"name": "Power pole", "w": 1, "h": 1, "kw": 0, "cost": {"trad": 4}},
	"vind": {"name": "Wind turbine", "w": 2, "h": 2, "kw": 40, "cost": {"plat": 12, "motor": 6, "trad": 12}},
	# vedpannan finns från det att golvet öppnas: billig el som måste matas med ved för hand
	"vedpanna": {"name": "Wood boiler", "w": 2, "h": 2, "kw": 80, "cost": {"plat": 12, "trad": 6}, "wood_ticks": 200, "wood_cap": 30},
	"kolkraft": {"name": "Coal plant", "w": 2, "h": 2, "kw": 240, "cost": {"plat": 20, "stal": 10, "motor": 4, "trad": 20}},
	"biokraft": {"name": "Bio plant", "w": 2, "h": 2, "kw": 360, "cost": {"plat": 20, "stal": 15, "motor": 6}, "fuel_ticks": 60},
	"sol": {"name": "Solar panel", "w": 2, "h": 2, "kw": 100, "cost": {"plat": 10, "lins": 8, "kretskort": 4, "trad": 10}},
}
## Kraftverk som eldas. De tänds bara när vinden och solen inte räcker.
const BURNERS := ["kolkraft", "vedpanna"]
const BATTERY_CAP := 8
const GARAGE_KW := 240 # en fast anslutning vid uppfinnarverkstaden
const POWER_WIRE := 8
const POWER_REACH := 3
const POWER_DRILL_KW := 20
const POWER_MACHINE_KW := 10 # per maskin i containern
const RELAY_KW := 20 # fältreläets elförbrukning
const RELAY_RADIUS := 40.0 # så långt från fältreläet går det att bygga på distans
const COAL_BURN_TICKS := 100 # ett kol räcker 5 sekunder vid full last
const COAL_CAP := 20
const WOOD_BURN_TICKS := 40 # en ved räcker 2 sekunder vid full last
const WOOD_CAP := 40
const COAL_IDLE := 0.1 # tomgång: så stor del av full förbrukning drar ett tänt verk som minst

# bänken
const BENCH_W := 10
const BENCH_H := 8
## Hallen: en fabrik av containrar. Ramen är större, och lådan i världen är som alltid halva ramen.
const HALL_W := 30
const HALL_H := 24
const HALL_START := Vector2i(20, 16)
const HALL_PORTS := [
	{"edge": 1, "offset": 7, "dir": "out", "item": null},
]
const HATCH_CAP := 50

# världen
# Världen sträcker sig västerut, norrut och söderut från garaget. Lastkajen ligger kvar vid östra kanten,
# och allt som byggdes i de äldre världarna (0..56, 0..36 och sedan -104..56, -48..84) står kvar där det stod.
# Från 2026-11-28 är världen 640 × 528 rutor: 16 gånger ytan, så att det lönar sig att köra.
const WORLD_X0 := -584
const WORLD_Y0 := -246
const WORLD_W := 640
const WORLD_H := 528
## Världen som den var före 2026-11-28. Där ligger de gamla fälten, och där växer det som förut.
const OLD_WORLD := Rect2i(-104, -48, 160, 132)
const WORLD_X1 := WORLD_X0 + WORLD_W
const WORLD_Y1 := WORLD_Y0 + WORLD_H

static func in_world(x: int, y: int, w := 1, h := 1) -> bool:
	return x >= WORLD_X0 and y >= WORLD_Y0 and x + w <= WORLD_X1 and y + h <= WORLD_Y1
const WORKBENCH_POS := Vector2i(10, 12)
const GARAGE := Rect2i(6, 8, 14, 12)
# Samma väggfält i modellen, gångnätet och transportkartan.
# Mellan dem finns två öppningar om tre rutor in från kolfältet.
const GARAGE_WALLS := [
	Rect2i(GARAGE.position.x, GARAGE.position.y - 1, 2, 1),
	Rect2i(GARAGE.position.x + 5, GARAGE.position.y - 1, 4, 1),
	Rect2i(GARAGE.end.x - 2, GARAGE.position.y - 1, 2, 1),
]

static func garage_wall(x: int, y: int) -> bool:
	if y != GARAGE.position.y - 1:
		return false
	for wall: Rect2i in GARAGE_WALLS:
		if wall.has_point(Vector2i(x, y)):
			return true
	return false

const DELIVERY := Rect2i(52, 16, 2, 4)
const PLAYER_START := Vector2(12.5, 18.5)
const PLAYER_SPEED := 6.0
const PLAYER_R := 0.3
const REACH := 10.0
# bilen
const CAR_COST := {"plat": 30, "motor": 6, "trad": 20}
## Lastbilen: ett flak på bilen. Det lastas och lossas vid ett lager, från förarplatsen.
const TRUCK_COST := {"plat": 40, "stal": 10, "motor": 4}
const TRUCK_SLOTS := 8 # buntar på flaket
const BOX_COST := {"plat": 80, "stal": 30, "motor": 12}
const BOX_SLOTS := 24
const BOX_SPEED := 14.0
const BOX_WHEELBASE := 3.35
const BOX_HALF_LENGTH := 2.8
const BOX_HALF_WIDTH := 1.03
const TRUCK_REACH := 4.0 # så nära ett lager måste lastbilen stå
const CARRIER_COST := {"plat": 30, "stal": 10, "motor": 6}
const CARRIER_SLOTS := 4 # buntar på bärarens flak
const CARRIER_SPEED := 7.0 # rutor per sekund; gubben går 6, bilen kör 16
const CARRIER_ACT_TICKS := 30 # att lasta eller lossa vid ett lager
const CARRIER_MAX := 6
const CARRIER_STEPS := 768 # tur och retur över hela kartan med tre rutor mellan vägpunkterna
const CARRIER_LOOP_GAP := 6.0 # slutar rutten längre än så från starten kör bäraren samma väg tillbaka
const CAR_SPEED := 16.0 # rutor per sekund; gubben går 6
const CAR_R := 0.7
const HITCH := 1.2 # dragkrok bakom bilen
const TRAILER_L := 2.15 # dragkrok till bakaxel
const TRAILER_MAX := 0.9 # största vinkel mot bilen i radianer
const CAR_REVERSE := 7.0 # backfart
const CAR_ACCEL := 22.0 # rutor per sekund i kvadrat
const CAR_BRAKE := 34.0
const CAR_WHEELBASE := 2.2
const CAR_STEER_MAX := 0.5 # framhjulens största utslag i radianer
const CAR_STEER_RATE := 4.0 # hur fort ratten vrids, utslag per sekund
const CAR_TURN_MAX := 2.4 # radianer per sekund
const MINE_TICKS := 12
# Träd huggs för hand, ett yxhugg per hackslag. Ett fällt träd växer upp igen efter ett dygn.
const CHOP_HITS := {"small": 4, "big": 8}
const WOOD_YIELD := {"small": 3, "big": 8}
const REGROW_TICKS := 14400
# lärlingar: robotar som upprepar en syssla du har visat dem
const ROBOT_COST := {"plat": 10, "motor": 2, "trad": 10}
const ROBOT_SPEED := 4.0 # rutor per sekund; gubben går 6
const ROBOT_MINE_TICKS := 30 # ett hackslag: 40 malm i minuten när den står still vid malmen
const ROBOT_ACT_TICKS := 20 # att fylla på ett kraftverk
const ROBOT_MAX := 24
const ROBOT_TREE_SEEK := 12 # så långt från det visade trädet letar den nästa träd att fälla
const ROBOT_SEEK := 6 # så långt från den visade rutan letar den ny malm av samma slag
## Ritningsstämpeln: mallar av det som står i världen, och byggplatser som lärlingarna bygger.
const TEMPLATE_SIDE := 24 # största sidan på ett markerat område
const TEMPLATE_MAX := 12
const SITE_MAX := 200
const ROBOT_BUILD_TICKS := 15
const ROBOT_CARRY := 10 # så mycket bär en lärling innan den går och lastar av
# odling: en bädd har fyra platser. Ett skott blir ett moget savträd, som skördas till bark.
const BED_PLOTS := 4
const GROW_TICKS := 960 # 48 sekunder i bördig jord
const BARK_YIELD := 3 # bark per skördat träd
const FERT_MAX := 1000 # bördigheten räknas i promille
const FERT_HARVEST := 50 # så mycket tär en skörd av ett träd
const FERT_REGEN := 2 # så mycket återhämtar sig jorden per sekund av sig själv
const FERT_COMPOST := 50 # så mycket ger ett skott som myllas ner
const FERT_SLOW := 500 # under det växer träden hälften så fort
const OVERFLOW_RANGE := 15.0 # så långt går en lärling till ett annat lager när det den lärt sig är fullt
const HAUL_RANGE := 60.0 # så långt mellan två lager bär en ledig lärling; längre än så är bärarens jobb
const DRILL_RATE := 30

# Malmen tar slut. `rich` är ungefär hur mycket varje ruta innehåller. Fälten nära garaget är små och
# magra, fälten längre bort är stora och rika.
const BAUXITE_SITE := Vector2(-505, -153)
const ORE_PATCHES := [
	{"item": "metall", "cx": 27.0, "cy": 9.0, "r": 4.2, "rich": 150},
	{"item": "koppar", "cx": 28.0, "cy": 26.0, "r": 4.2, "rich": 150},
	{"item": "kisel", "cx": 42.0, "cy": 9.0, "r": 3.8, "rich": 150},
	{"item": "metall", "cx": 44.0, "cy": 29.0, "r": 3.2, "rich": 150},
	{"item": "koppar", "cx": 8.0, "cy": 30.0, "r": 3.0, "rich": 150},
	{"item": "kol", "cx": 16.0, "cy": 3.0, "r": 3.0, "rich": 150},
	{"item": "kol", "cx": 37.0, "cy": 31.5, "r": 2.6, "rich": 150},
	# kristall: små fyndigheter som inte går att borra
	{"item": "kristall", "cx": 18.0, "cy": 26.5, "r": 2.0, "rich": 60},
	{"item": "kristall", "cx": 2.0, "cy": 16.0, "r": 2.4, "rich": 80},
	{"item": "kristall", "cx": 22.0, "cy": 42.0, "r": 2.6, "rich": 90},
	{"item": "kristall", "cx": -22.0, "cy": 6.0, "r": 3.0, "rich": 140},
	{"item": "kristall", "cx": 10.0, "cy": -22.0, "r": 3.0, "rich": 140},
	{"item": "kristall", "cx": -60.0, "cy": 40.0, "r": 4.0, "rich": 260},
	{"item": "kristall", "cx": -75.0, "cy": -40.0, "r": 4.0, "rich": 260},
	# is: ett enda fält, långt norrut bakom berg och sjö. Dit måste man bygga en linje.
	{"item": "is", "cx": -6.0, "cy": -165.0, "r": 7.5, "rich": 2400},
	# mellanfälten
	{"item": "metall", "cx": -12.0, "cy": 14.0, "r": 5.5, "rich": 400},
	{"item": "metall", "cx": 20.0, "cy": -30.0, "r": 5.0, "rich": 400},
	{"item": "koppar", "cx": -10.0, "cy": 44.0, "r": 5.5, "rich": 400},
	{"item": "koppar", "cx": 30.0, "cy": 66.0, "r": 5.0, "rich": 400},
	{"item": "kisel", "cx": -25.0, "cy": -12.0, "r": 5.0, "rich": 400},
	{"item": "kisel", "cx": 44.0, "cy": -28.0, "r": 4.5, "rich": 400},
	{"item": "kol", "cx": -30.0, "cy": 30.0, "r": 5.0, "rich": 400},
	{"item": "kol", "cx": 5.0, "cy": 60.0, "r": 4.5, "rich": 400},
	# de stora fälten långt bort
	{"item": "metall", "cx": -48.0, "cy": -20.0, "r": 7.0, "rich": 700},
	{"item": "metall", "cx": -80.0, "cy": 50.0, "r": 8.0, "rich": 900},
	{"item": "koppar", "cx": -55.0, "cy": 20.0, "r": 7.0, "rich": 700},
	{"item": "koppar", "cx": -85.0, "cy": -25.0, "r": 8.0, "rich": 900},
	{"item": "kisel", "cx": -65.0, "cy": 64.0, "r": 7.0, "rich": 700},
	{"item": "kisel", "cx": -95.0, "cy": 10.0, "r": 7.0, "rich": 900},
	{"item": "kol", "cx": -70.0, "cy": -5.0, "r": 6.5, "rich": 700},
	{"item": "kol", "cx": -40.0, "cy": 72.0, "r": 7.0, "rich": 900},
	# de nya markerna: fälten blir större och rikare ju längre från garaget de ligger
	{"item": "metall", "cx": -67.0, "cy": -63.0, "r": 8.2, "rich": 1300},
	{"item": "koppar", "cx": -14.0, "cy": 136.0, "r": 8.3, "rich": 1300},
	{"item": "kisel", "cx": -24.0, "cy": -102.0, "r": 8.3, "rich": 1350},
	{"item": "kol", "cx": -72.0, "cy": 135.0, "r": 8.4, "rich": 1400},
	{"item": "metall", "cx": 35.0, "cy": -132.0, "r": 8.5, "rich": 1450},
	{"item": "koppar", "cx": -145.0, "cy": 30.0, "r": 8.5, "rich": 1450},
	{"item": "kisel", "cx": -101.0, "cy": -104.0, "r": 8.5, "rich": 1500},
	{"item": "kol", "cx": 12.0, "cy": 186.0, "r": 8.5, "rich": 1500},
	{"item": "kristall", "cx": -47.0, "cy": -150.0, "r": 5.1, "rich": 440},
	{"item": "metall", "cx": -152.0, "cy": -69.0, "r": 8.7, "rich": 1550},
	{"item": "koppar", "cx": -51.0, "cy": 209.0, "r": 8.8, "rich": 1600},
	{"item": "kisel", "cx": -121.0, "cy": 180.0, "r": 8.8, "rich": 1650},
	{"item": "kol", "cx": -98.0, "cy": -170.0, "r": 8.9, "rich": 1650},
	{"item": "metall", "cx": -212.0, "cy": 42.0, "r": 8.9, "rich": 1700},
	{"item": "koppar", "cx": -46.0, "cy": -202.0, "r": 8.9, "rich": 1700},
	{"item": "kisel", "cx": -202.0, "cy": 115.0, "r": 9.0, "rich": 1700},
	{"item": "kol", "cx": 16.0, "cy": 254.0, "r": 9.0, "rich": 1750},
	{"item": "kristall", "cx": -175.0, "cy": 185.0, "r": 5.3, "rich": 500},
	{"item": "metall", "cx": -59.0, "cy": 261.0, "r": 9.1, "rich": 1800},
	{"item": "koppar", "cx": -165.0, "cy": -162.0, "r": 9.1, "rich": 1800},
	{"item": "kisel", "cx": -242.0, "cy": -8.0, "r": 9.1, "rich": 1800},
	{"item": "kol", "cx": -239.0, "cy": -71.0, "r": 9.2, "rich": 1850},
	{"item": "metall", "cx": -230.0, "cy": 159.0, "r": 9.3, "rich": 1900},
	{"item": "koppar", "cx": -147.0, "cy": 253.0, "r": 9.3, "rich": 1900},
	{"item": "kisel", "cx": -264.0, "cy": 99.0, "r": 9.3, "rich": 1900},
	{"item": "kol", "cx": -226.0, "cy": -171.0, "r": 9.4, "rich": 1950},
	{"item": "kristall", "cx": -294.0, "cy": -31.0, "r": 5.5, "rich": 540},
	{"item": "metall", "cx": -319.0, "cy": 37.0, "r": 9.6, "rich": 2050},
	{"item": "koppar", "cx": -291.0, "cy": 167.0, "r": 9.6, "rich": 2100},
	{"item": "kisel", "cx": -284.0, "cy": -164.0, "r": 9.7, "rich": 2100},
	{"item": "kol", "cx": -264.0, "cy": 234.0, "r": 9.7, "rich": 2150},
	{"item": "metall", "cx": -329.0, "cy": 109.0, "r": 9.7, "rich": 2150},
	{"item": "koppar", "cx": -365.0, "cy": -34.0, "r": 9.9, "rich": 2250},
	{"item": "kisel", "cx": -352.0, "cy": -129.0, "r": 10.0, "rich": 2250},
	{"item": "kol", "cx": -363.0, "cy": 169.0, "r": 10.0, "rich": 2300},
	{"item": "kristall", "cx": -317.0, "cy": 264.0, "r": 5.9, "rich": 620},
	{"item": "metall", "cx": -356.0, "cy": -224.0, "r": 10.3, "rich": 2450},
	{"item": "koppar", "cx": -385.0, "cy": 223.0, "r": 10.3, "rich": 2450},
	{"item": "kisel", "cx": -427.0, "cy": 146.0, "r": 10.4, "rich": 2500},
	{"item": "kol", "cx": -447.0, "cy": -66.0, "r": 10.4, "rich": 2550},
	{"item": "metall", "cx": -456.0, "cy": -4.0, "r": 10.4, "rich": 2550},
	{"item": "koppar", "cx": -411.0, "cy": -193.0, "r": 10.5, "rich": 2550},
	{"item": "kisel", "cx": -440.0, "cy": -122.0, "r": 10.5, "rich": 2550},
	{"item": "kol", "cx": -451.0, "cy": 227.0, "r": 10.7, "rich": 2700},
	{"item": "kristall", "cx": -484.0, "cy": 130.0, "r": 6.2, "rich": 700},
	{"item": "metall", "cx": -484.0, "cy": -174.0, "r": 10.8, "rich": 2750},
	{"item": "koppar", "cx": -538.0, "cy": 75.0, "r": 11.0, "rich": 2850},
	{"item": "kisel", "cx": -547.0, "cy": 9.0, "r": 11.0, "rich": 2850},
	{"item": "kol", "cx": -543.0, "cy": -63.0, "r": 11.0, "rich": 2850},
	{"item": "metall", "cx": -508.0, "cy": 258.0, "r": 11.0, "rich": 2900},
	{"item": "koppar", "cx": -550.0, "cy": 135.0, "r": 11.0, "rich": 2900},
	{"item": "kisel", "cx": -511.0, "cy": -220.0, "r": 11.0, "rich": 2900},
	{"item": "kol", "cx": -561.0, "cy": -174.0, "r": 11.0, "rich": 3000},
	{"item": "kristall", "cx": -565.0, "cy": -230.0, "r": 6.5, "rich": 800},
	# Läggs på befintlig fri mark. Påverkar inte stränder, berg eller äldre fyndigheter.
	{"item": "bauxit", "cx": BAUXITE_SITE.x, "cy": BAUXITE_SITE.y, "r": 8.0, "rich": 2200, "preserve": true},
	{"item": "litium", "cx": -488.0, "cy": 188.0, "r": 6.3, "rich": 1300, "preserve": true},
	{"item": "litium", "cx": -54.0, "cy": 181.0, "r": 2.0, "rich": 4, "preserve": true},
]

## Isfältet och snön runt det.
const ICE_FIELD := Vector2(-6.0, -165.0)
const SNOW_R := 30.0

# mätning vid försegling
const MEASURE_TICKS := 12000 # 10 minuter
const MEASURE_WARMUP := 2400 # 2 minuter räknas inte
const FLOW_BUFFER_SECONDS := 10.0

const DEFAULT_PORTS := [
	{"edge": 3, "offset": 1, "dir": "in", "item": "metall"},
	{"edge": 3, "offset": 3, "dir": "in", "item": "koppar"},
	{"edge": 3, "offset": 5, "dir": "in", "item": "kisel"},
	{"edge": 1, "offset": 3, "dir": "out", "item": null},
]

# Lastkajen försörjer monteringen i fem aktiva minuter. Varje vara har sin egen takt.
const EXPEDITION := {"is": 10, "drivcell": 6, "kraftmodul": 4}
const LOAD_MINUTES := 5
const LOAD_TICKS := LOAD_MINUTES * TICKS_PER_MIN

const ORDERS := [
	{"id": 1, "text": "Make 10 plate", "kind": "count", "item": "plat", "amount": 10,
		"unlocks": ["drill"], "reward": {"plat": 10},
		"flavor": "Go to the metal field (WASD) and hold the left mouse button on the ore. Then go to the workbench in the garage, press E and click the metal hatch."},
	{"id": 2, "text": "Make 30 wire", "kind": "count", "item": "trad", "amount": 30,
		"unlocks": ["montering", "recipe:motor", "splitter"], "reward": {"plat": 10},
		"flavor": "Mine 15 copper by hand. At the bench (E), run a belt from the copper hatch through a wire drawer to Stores. Load the copper hatch."},
	{"id": 3, "text": "Deliver 20 motors", "kind": "count", "item": "motor", "amount": 20,
		"unlocks": ["floor"], "reward": {"plat": 80, "trad": 40},
		"flavor": "The assembler is unlocked. One motor = 1 plate + 3 wire. Lead both plate and wire into the assembler, and lay a belt from the green arrow to Stores. That is where the motors are counted."},
	{"id": 4, "text": "Deliver 45 motors/min for 2 min", "kind": "flow", "item": "motor", "amount": 45, "minutes": 2,
		"unlocks": [], "reward": {"plat": 120, "trad": 80},
		"flavor": "Run poles from the workshop to your factory. Add your two turbines on open ground. Check what the dock accepts before connecting belts."},
	{"id": 5, "text": "Circuit boards 10/min for 2 min", "kind": "flow", "item": "kretskort", "amount": 10, "minutes": 2,
		"unlocks": [], "reward": {"plat": 150, "trad": 100, "kretskort": 20},
		"flavor": "Research the Furnace (F) with 20 motors. Combine 1 wafer and 2 wire. This order pays 20 boards, enough to research Sensor."},
	{"id": 6, "text": "Probe module 6/min for 3 min", "kind": "flow", "item": "sondmodul", "amount": 6, "minutes": 3,
		"unlocks": [], "reward": {},
		"flavor": "Research Sensor, Servo and Probe module. The last project lets one assembler make both servos for each module."},
	{"id": 7, "text": "Moon lander 1/min for 3 min", "kind": "flow", "item": "manlandare", "amount": 1, "minutes": 3,
		"unlocks": ["recipe:kraftmodul"], "reward": {},
		"flavor": "Choose New hall on the drawing board (Tab). Feed 2 probe modules, 1 navigator and 4 frames into Final assembly. Seal the hall and power it on the floor."},
	{"id": 8, "text": "Earth's final order", "kind": "expedition", "item": "kraftmodul", "unlocks": [], "reward": {},
		"flavor": "Route ice, fuel cells and power modules to the dock. Open the expedition (O) to check supplies. If a delivery stops, loading pauses and all cargo stays here."},
]

## Forskningsträdet. Roten är förseglingen (beställning 3). Varje projekt betalas med varor ur ryggsäcken
## medan det är aktivt. `needs` är projektet ovanför i trädet. `unlocks` är byggnader, farkoster och recept
## som projektet låser upp. `fx` är uppgraderingar: nyckel -> värde. `when` är en upplåsning som måste
## finnas innan projektet går att starta (kolet måste vara hittat).
const RESEARCH := [
	{"id": "band1", "name": "Fast belts I", "icon": "tool:belt", "cost": {"motor": 40},
		"text": "The belts run 150/min instead of 120.", "fx": {"belt_step": 8}},
	{"id": "band2", "name": "Fast belts II", "icon": "tool:belt", "cost": {"motor": 80, "stal": 40}, "needs": "band1",
		"text": "The belts run 240/min.", "fx": {"belt_step": 5}},
	{"id": "bro", "name": "Belt bridge", "icon": "tool:bridge", "cost": {"plat": 40},
		"text": "New building: the belt bridge. Belts can cross each other.", "fx": {}, "unlocks": ["bridge"]},
	{"id": "lager", "name": "Storage", "icon": "tool:lager", "cost": {"plat": 30, "trad": 20}, "needs": "bro",
		"text": "New building: the storage. It has 20 slots with a stack of 20 of the same item in each. Belts and apprentices leave items there, and you take out and put in by hand. If a belt leads away from the front of the storage, it hands the items out onto the belt.", "fx": {}, "unlocks": ["lager"]},
	{"id": "sorterare", "name": "Sorter", "icon": "tool:sorter", "cost": {"kretskort": 20}, "needs": "lager",
		"text": "New building: the sorter. One item goes left, everything else straight ahead.", "fx": {}, "unlocks": ["sorter"]},
	{"id": "vind", "name": "Wind power", "icon": "power:vind", "cost": {"plat": 20, "trad": 20, "motor": 12},
		"text": "Build more wind turbines. Check the wind map and leave 8 tiles between towers.", "fx": {}, "unlocks": ["vind"]},
	{"id": "borr1", "name": "Drill II", "icon": "tool:drill", "cost": {"motor": 30},
		"text": "The drills give 45/min instead of 30.", "fx": {"drill_rate": 45}},
	{"id": "borr2", "name": "Drill III", "icon": "tool:drill", "cost": {"motor": 60, "stal": 40}, "needs": "borr1",
		"text": "The drills give 60/min.", "fx": {"drill_rate": 60}},
	{"id": "sparsam", "name": "Thrifty drilling", "icon": "item:metall", "cost": {"stal": 60}, "needs": "borr2",
		"text": "Every third ore costs the field nothing. The fields last half as long again.", "fx": {"spare": 3}},
	{"id": "verktyg", "name": "Hand tools", "icon": "tool:select", "cost": {"plat": 40, "trad": 20}, "needs": "borr1",
		"text": "You mine and craft by hand twice as fast.", "fx": {"hand": 2}},
	{"id": "stovlar", "name": "Boots and scope", "icon": "tool:select", "cost": {"plat": 60, "trad": 40}, "needs": "verktyg",
		"text": "You walk a third faster and reach half as far again.", "fx": {"speed": 8.0, "reach": 15.0}},
	{"id": "ugn", "name": "Furnace", "icon": "machine:ugn", "cost": {"motor": 20},
		"text": "New building: the furnace, which makes wafer from silicon. The assembler can build circuit boards and frames.", "fx": {},
		"unlocks": ["ugn", "recipe:kretskort", "recipe:ram"]},
	{"id": "sensor", "name": "Sensor", "icon": "item:sensor", "cost": {"kretskort": 20}, "needs": "ugn",
		"text": "New recipe in the assembler: sensor = 1 circuit board + 1 wafer.", "fx": {}, "unlocks": ["recipe:sensor"]},
	{"id": "servo", "name": "Servo", "icon": "item:servo", "cost": {"motor": 20, "kretskort": 20}, "needs": "sensor",
		"text": "New recipe in the assembler: servo = 1 motor + 1 circuit board.", "fx": {}, "unlocks": ["recipe:servo"]},
	{"id": "sond", "name": "Probe module", "icon": "item:sondmodul", "cost": {"servo": 10, "sensor": 10}, "needs": "servo",
		"text": "Assemble 1 frame, 2 servos and 1 sensor into a probe module. Select Servo pair to turn 2 motors and 1 board into 2 servos.", "fx": {}, "unlocks": ["recipe:sondmodul", "recipe:servo_par"]},
	{"id": "smaltverk", "name": "Smelter", "icon": "machine:smaltverk", "cost": {"motor": 30}, "when": "kol",
		"when_text": "Put coal in your backpack. Mine it or collect it from storage.",
		"text": "New building: the smelter, which makes steel from 2 metal and 1 coal.", "fx": {}, "unlocks": ["smaltverk"]},
	{"id": "kolkraft", "name": "Coal plant", "icon": "power:kolkraft", "cost": {"stal": 20, "motor": 10}, "needs": "smaltverk",
		"text": "Burn coal or wood for up to 240 kW when wind and sun fall short.", "fx": {},
		"unlocks": ["kolkraft"]},
	{"id": "tryck", "name": "Pressure vessel", "icon": "item:tryckkarl", "cost": {"stal": 20}, "needs": "smaltverk",
		"text": "New recipe in the assembler: pressure vessel = 2 steel + 1 carbon fibre.", "fx": {}, "unlocks": ["recipe:tryckkarl"]},
	{"id": "motorstal", "name": "Motor from steel", "icon": "item:motor", "cost": {"stal": 30}, "needs": "tryck",
		"text": "New recipe in the assembler: motor = 1 steel + 2 wire.", "fx": {}, "unlocks": ["recipe:motor_stal"]},
	{"id": "folie", "name": "Wire from foil", "icon": "item:folie", "cost": {"tryckkarl": 10}, "needs": "motorstal",
		"text": "The press makes foil from copper, and the wire drawer draws 3 wire from each foil.", "fx": {},
		"unlocks": ["recipe:folie", "recipe:trad_folie"]},
	{"id": "bil", "name": "The Car", "icon": "model:car", "cost": {"plat": 30, "trad": 20},
		"text": "New vehicle: a car to build and drive. It is almost three times as fast as you.", "fx": {}, "unlocks": ["bil"]},
	{"id": "bil2", "name": "Stronger motor", "icon": "model:car", "cost": {"motor": 30, "stal": 10}, "needs": "bil",
		"text": "The car does 22 tiles a second instead of 16.", "fx": {"car_speed": 22.0}},
	{"id": "lastbil", "name": "Freight vehicles", "icon": "model:car", "cost": {"motor": 30, "stal": 20}, "needs": "bil2",
		"text": "Fit a flatbed to a car for 8 stacks or build a separate box truck for 24. Load at storages from the driver's seat.", "fx": {}, "unlocks": ["lastbil"]},
	{"id": "barare", "name": "Carrier + van", "icon": "vehicle:pack", "cost": {"motor": 40, "stal": 30}, "needs": "lastbil",
		"text": "Record a route for a carrier (4 stacks) or a box truck (24). Build a supply van in Backpack (Q) to collect supplies for you.", "fx": {}, "unlocks": ["barare"]},
	{"id": "robot", "name": "Apprentice", "icon": "tool:robot", "cost": {"plat": 40, "motor": 10},
		"text": "New helper: the apprentice. Show it a chore by hand, and it repeats it until you say otherwise.", "fx": {},
		"unlocks": ["robot"]},
	{"id": "robot2", "name": "Fast apprentices", "icon": "tool:robot", "cost": {"motor": 30, "kretskort": 10}, "needs": "robot",
		"text": "The apprentices walk and work twice as fast.", "fx": {"robot_speed": 2}},
	{"id": "slipverk", "name": "Grinder", "icon": "machine:slipverk", "cost": {"kretskort": 20, "stal": 20}, "when": "kristall",
		"when_text": "Find crystal first. It can't be drilled: mine it by hand.",
		"text": "New building: the grinder, which grinds a lens from 2 crystal. Apprentices carry the crystal to a storage, and a belt from the front of the storage takes it on.", "fx": {},
		"unlocks": ["slipverk"]},
	{"id": "odling", "name": "Cultivation", "icon": "tool:odling", "cost": {"plat": 40, "ved": 20}, "when": "savskott",
		"when_text": "Find a sapling first. Fell a tree: there is one among the roots.",
		"text": "New building: the planter bed, where four saplings grow into sap trees. Harvest the bark, press it into resin, and let the nursery turn part of the bark into new saplings. Apprentices can tend the bed.", "fx": {},
		"unlocks": ["odling", "plantskola"]},
	{"id": "vatskor", "name": "Liquids", "icon": "vatska:tank", "cost": {"harts": 20, "stal": 20}, "needs": "odling",
		"text": "New buildings: pipes, the glass tank, the water pump (at a lake), the extractor that presses raw sap from sap bark, the distiller that makes biofuel from raw sap, and the irrigator that supplies planter beds.", "fx": {},
		"unlocks": ["vatska"]},
	{"id": "aluminium", "name": "Aluminium", "icon": "item:aluminium", "cost": {"stal": 30, "motor": 15, "kretskort": 10}, "needs": "vatskor",
		"when": "lastbil", "when_text": "Research Freight vehicles to carry the mobile station.",
		"text": "Find red bauxite in the northwest. A refinery turns 4 bauxite and 2 litres of water into 1 aluminium. Ship the metal to save space.", "fx": {}, "unlocks": ["aluminium"]},
	{"id": "lastdronare", "name": "Cargo drones", "icon": "item:laddat", "cost": {"aluminium": 12, "kretskort": 8, "laddat": 2}, "needs": "batteri",
		"text": "Fly 40 items over lakes and hills. Supply the home dock with charged batteries. Open Distribution (U) after researching the Carrier.", "fx": {}, "unlocks": ["lastdronare"]},
	{"id": "batteri", "name": "Battery logistics", "icon": "item:laddat", "cost": {"aluminium": 12, "grafit": 8, "litium": 1}, "needs": "aluminium",
		"text": "Find lithium in the south and southwest. Make batteries from lithium, graphite and copper. Charge them at home, supply an outpost and bring the empties back.", "fx": {}, "unlocks": ["batteri", "recipe:batteri", "batteribank"]},
	{"id": "fraktion", "name": "Fractionation", "icon": "vatska:fraktionator", "cost": {"harts": 40, "kretskort": 20}, "needs": "vatskor",
		"text": "New buildings: the fractionator, which gets tar resin, biofuel and nutrient out of raw sap and water at once, the cracker that turns one liquid into another or into resin, and the overflow valve that lets through what a full tank cannot hold.", "fx": {},
		"unlocks": ["fraktion"]},
	{"id": "skordare", "name": "Harvester", "icon": "vatska:skordare", "cost": {"savbark": 30, "motor": 10}, "needs": "odling",
		"text": "New building: the harvester. It tends the planter beds around it by itself: it harvests ripe trees and plants saplings that come by belt. The bark goes out on a belt or into a storage next to it.", "fx": {}, "unlocks": ["skordare"]},
	{"id": "biokraft", "name": "Bio plant", "icon": "power:biokraft", "cost": {"stal": 40, "motor": 20}, "needs": "vatskor",
		"text": "New building: the bio plant. It burns biofuel straight from a pipe and gives 360 kW.", "fx": {}, "unlocks": ["biokraft"]},
	{"id": "hartskort", "name": "Resin boards", "icon": "item:kretskort", "cost": {"harts": 20}, "needs": "odling",
		"text": "New recipe in the assembler: circuit board = 1 wafer + 1 resin. No copper needed.", "fx": {}, "unlocks": ["recipe:kretskort_harts"]},
	{"id": "sele", "name": "Carrying harness", "icon": "tool:robot", "cost": {"lins": 10, "motor": 20}, "needs": "robot2",
		"text": "The apprentices carry 20 at a time instead of 10.", "fx": {"robot_carry": 20}},
	{"id": "sol", "name": "Solar panel", "icon": "power:sol", "cost": {"lins": 20}, "needs": "slipverk",
		"text": "Up to 100 kW in daylight and 0 at night. Connect a backup plant or battery bank.", "fx": {}, "unlocks": ["sol"]},
	{"id": "laser", "name": "Laser", "icon": "item:laser", "cost": {"lins": 20, "kretskort": 10}, "needs": "sol",
		"text": "New recipe in the assembler: laser = 1 lens + 1 circuit board + 1 steel.", "fx": {}, "unlocks": ["recipe:laser"]},
	{"id": "navigator", "name": "Navigator", "icon": "item:navigator", "cost": {"laser": 10, "sensor": 10}, "needs": "laser",
		"text": "New recipe in the assembler: navigator = 1 laser + 1 sensor + 1 pressure vessel.", "fx": {}, "unlocks": ["recipe:navigator"]},
	{"id": "ram1", "name": "Bigger frame I", "icon": "tool:copy", "cost": {"motor": 50, "plat": 100},
		"text": "The drawing board's frame can be 12 × 9 instead of 10 × 8.", "fx": {"frame_w": 12, "frame_h": 9}},
	{"id": "ram2", "name": "Bigger frame II", "icon": "tool:copy", "cost": {"motor": 100, "stal": 60}, "needs": "ram1",
		"text": "The drawing board's frame can be 14 × 10.", "fx": {"frame_w": 14, "frame_h": 10}},
	{"id": "mall", "name": "Blueprint stamp", "icon": "tool:belt", "cost": {"motor": 40, "kretskort": 20}, "needs": "robot",
		"text": "Mark an area in the world and save it as a template. Stamp the template where you want it again. Idle apprentices build it with items from the storages.", "fx": {}, "unlocks": ["mall"]},
	{"id": "rela", "name": "Field relay", "icon": "tool:rela", "cost": {"kretskort": 30, "stal": 20, "motor": 20}, "needs": "mall",
		"text": "New building: the field relay. Gives remote control within 40 tiles when powered (20 kW). Jump there on the map and lay build sites for apprentices on location.", "fx": {}, "unlocks": ["rela"]},
	{"id": "hall", "name": "The Hall", "icon": "tool:copy", "cost": {"motor": 60, "kretskort": 30}, "needs": "ram2",
		"text": "New level: the hall. On the drawing board you place containers in a frame of up to 30 × 24 and seal them into a single building. If you change a container, the halls follow.", "fx": {}, "unlocks": ["hall"]},
	{"id": "slutmontering", "name": "Final assembly", "icon": "item:manlandare", "cost": {"sondmodul": 20, "navigator": 10}, "needs": "hall",
		"text": "The hall's own machine. It puts together a moon lander from 2 probe modules, 1 navigator and 4 frames, and can only be placed in a hall next to the containers that feed it.", "fx": {}, "unlocks": ["slutmontering"]},
	{"id": "frikopior", "name": "Two free copies", "icon": "tool:copy", "cost": {"motor": 60}, "needs": "ram1",
		"text": "You may place two containers without paying.", "fx": {"free_copies": 2}},
]

# Projektet slås upp vid varje bandleverans, hämtning och statusvisning.
static var _projects := {}

static func research_def(id: String):
	if _projects.is_empty():
		for r in RESEARCH:
			_projects[r.id] = r
	return _projects.get(id)

## Recept som kräver en ritning (upplåsning "recipe:<id>") innan en form byter till dem.
const GATED_VERBS := ["folie", "trad_folie"]

## Bergslagets beställningar. De öppnas när spelaren har hittat kol och löper bredvid Norrskens.
const SIDE_ORDERS := [
	{"id": 1, "text": "Deliver 20 steel", "kind": "count", "item": "stal", "amount": 20,
		"unlocks": [], "reward": {"plat": 60, "trad": 30},
		"flavor": "Research the Smelter (F). It makes steel from 2 metal and 1 coal. Place a drill on the coal and build a steel line."},
	{"id": 2, "text": "Pressure vessels 6/min for 2 min", "kind": "flow", "item": "tryckkarl", "amount": 6, "minutes": 2,
		"unlocks": [], "reward": {"plat": 100, "trad": 60},
		"flavor": "Research Pressure vessel (F). Pressure vessel = 2 steel + 1 carbon fibre. The wire drawer draws carbon fibre from coal."},
	{"id": 3, "text": "Deliver 20 lenses", "kind": "count", "item": "lins", "amount": 20,
		"unlocks": [], "reward": {"plat": 100, "stal": 40},
		"flavor": "Bergslaget wants optics for its mines. Crystal can't be drilled. Mine it by hand, research the Grinder (F) and let apprentices carry the crystal to a storage with a belt out."},
	{"id": 4, "text": "Navigators 4/min for 2 min", "kind": "flow", "item": "navigator", "amount": 4, "minutes": 2,
		"unlocks": [], "reward": {"plat": 200, "stal": 80},
		"flavor": "Research Laser and Navigator (F). Navigator = 1 laser + 1 sensor + 1 pressure vessel."},
	{"id": 5, "text": "Deliver 20 aluminium", "kind": "count", "item": "aluminium", "amount": 20,
		"unlocks": [], "reward": {"stal": 20, "motor": 10},
		"flavor": "Research Liquids and Freight vehicles. Pick Aluminium (F), take the station to the northwest bauxite field and bring the cores home."},
	{"id": 6, "text": "Aluminium 12/min for 3 min", "kind": "flow", "item": "aluminium", "amount": 12, "minutes": 3,
		"unlocks": [], "reward": {"aluminium": 20, "kretskort": 10},
		"flavor": "Refine near the mine to fit four times as much metal on the truck. Keep a buffer at the dock between trips."},
]

## Frostvikens beställningar. De öppnas när bilen finns: isen ligger för långt bort för att gå till.
const ICE_ORDERS := [
	{"id": 1, "text": "Deliver 200 ice", "kind": "count", "item": "is", "amount": 200,
		"unlocks": [], "reward": {"stal": 60, "motor": 20}, "short": "The ice field lies straight north on the map (M).",
		"flavor": "Ice is found in only one place: far to the north, behind mountain and lake (the map, M: the light blue field straight up from the garage). Drive there, mine or drill, and haul the ice home. It is counted at the loading dock: unload into a storage there and run a belt to the dock."},
	{"id": 2, "text": "Ice 30/min for 3 min", "kind": "flow", "item": "is", "amount": 30, "minutes": 3,
		"unlocks": [], "reward": {"stal": 120, "motor": 40}, "short": "Drills with their own power at the ice field, and belts or carriers home.",
		"flavor": "Now the ice should come by itself. The drills up there need their own power: a pole doesn't reach that far. Then a belt all the way, or carriers on a route around mountain and water."},
	{"id": 3, "text": "Deliver 30 fuel cells", "kind": "count", "item": "drivcell", "amount": 30,
		"unlocks": [], "reward": {"stal": 150, "kretskort": 40}, "short": "A bottling plant fills pressure vessels with biofuel.",
		"flavor": "Frostviken wants fuel, not ice: fuel cells. A fuel cell is a pressure vessel filled with 6 litres of biofuel in a bottling plant. Grow sap trees, research Liquids, press the bark to raw sap and distil it. The bottling plant stands next to the pipe with the biofuel, and the cells go by belt to the loading dock."},
	{"id": 4, "text": "Fuel cells 6/min for 3 min", "kind": "flow", "item": "drivcell", "amount": 6, "minutes": 3,
		"unlocks": [], "reward": {"stal": 300, "kretskort": 80, "motor": 60}, "short": "36 litres of biofuel a minute: more than one distiller gives.",
		"flavor": "Now the cells should come by themselves, six a minute. That takes 36 litres of biofuel a minute, more than one distiller gives. Build more of them, or research Fractionation and crack the tar resin into fuel. And the pressure vessels have to keep coming too."},
]

static func recipe_name(rid) -> String:
	if rid == null or not RECIPES.has(rid):
		return "–"
	return t(RECIPES[rid].get("name", "")) if RECIPES[rid].has("name") else item_name(RECIPES[rid].output)

const UNLOCK_NAMES := {
	"aluminium": "Aluminium refinery", "batteri": "Charger", "batteribank": "Battery bank",
	"smaltverk": "Smelter", "kol": "Coal",
	"belt": "Belt", "drill": "Drill", "montering": "Assembler", "splitter": "Splitter", "floor": "Sealing",
	"ugn": "Furnace", "sorter": "Sorter", "bridge": "Belt bridge", "el": "Power supply",
	"vind": "Wind power", "bil": "The Car", "lager": "Storage", "kolkraft": "Coal plant", "robot": "Apprentice",
	"kristall": "Crystal", "slipverk": "Grinder", "matare": "Feeder", "sol": "Solar panel", "hall": "The Hall", "mall": "Blueprint stamp", "rela": "Field relay", "odling": "Planter bed", "skordare": "Harvester", "vatska": "Liquids", "fraktion": "Fractionation", "biokraft": "Bio plant", "plantskola": "Nursery", "savskott": "Sapling", "lastbil": "Freight vehicles", "barare": "Carrier + van", "lastdronare": "Cargo drones", "slutmontering": "Final assembly", "frostviken": "Frostviken",
}

static func item_name(it) -> String:
	return t(ITEM_INFO[it].name) if it != null and ITEM_INFO.has(it) else "–"

static func item_color(it) -> Color:
	return ITEM_INFO[it].color if it != null and ITEM_INFO.has(it) else Color.WHITE

## Visar bara det som återstår. En tom lista ska inte ge någon varning.
static func missing_text(missing: Dictionary) -> String:
	if missing.is_empty():
		return ""
	var items := []
	for it in missing:
		items.append("%s × %d" % [item_name(it), missing[it]])
	return t("Still needed") + "   " + "  ·  ".join(items)

## Korta skyltar och listor har plats för en vara. Detaljerna visar hela listan.
static func missing_short(missing: Dictionary) -> String:
	if missing.is_empty():
		return ""
	var it: String = missing.keys()[0]
	var caption := t("Missing %d %s") % [missing[it], item_name(it).to_lower()]
	if missing.size() > 1:
		caption += " +%d" % (missing.size() - 1)
	return caption

static func cost_label(c: Dictionary) -> String:
	var parts := []
	for it in c:
		if c[it]:
			parts.append("%d %s" % [c[it], item_name(it).to_lower()])
	return ", ".join(parts) if parts.size() > 0 else t("free")
