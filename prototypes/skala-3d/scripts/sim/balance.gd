extends RefCounted
## Alla speltal på ett ställe. Samma värden som webbversionen (src/sim/balance.ts).

const TPS := 20
const TICKS_PER_MIN := TPS * 60
const BELT_STEP := 10 # ticks per ruta -> 120/min

const ITEMS := ["metall", "koppar", "kisel", "kol", "plat", "trad", "wafer", "folie", "grafit", "kolfiber", "stal",
	"motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul",
	"kristall", "lins", "laser", "navigator", "ved", "manlandare", "is"]
const RAW := ["metall", "koppar", "kisel", "kol", "kristall", "is"]
## Det som inte går att borra. Det bryts för hand eller av en lärling.
const HAND_ONLY := ["kristall"]

const ITEM_INFO := {
	"metall": {"name": "Metall", "color": Color("8a8f99")},
	"koppar": {"name": "Koppar", "color": Color("c8743a")},
	"kisel": {"name": "Kisel", "color": Color("6d7fb0")},
	"plat": {"name": "Plåt", "color": Color("c9d1dc")},
	"trad": {"name": "Tråd", "color": Color("f0a050")},
	"wafer": {"name": "Wafer", "color": Color("8fb3ff")},
	"motor": {"name": "Motor", "color": Color("5cc489")},
	"ram": {"name": "Ram", "color": Color("b0b8c4")},
	"kretskort": {"name": "Kretskort", "color": Color("3fae5a")},
	"sensor": {"name": "Sensor", "color": Color("d65fd0")},
	"servo": {"name": "Servo", "color": Color("e0c640")},
	"sondmodul": {"name": "Sondmodul", "color": Color("ff6a6a")},
	"kol": {"name": "Kol", "color": Color("6e7480")},
	"folie": {"name": "Folie", "color": Color("e8a070")},
	"grafit": {"name": "Grafit", "color": Color("a0a6b0")},
	"kolfiber": {"name": "Kolfiber", "color": Color("5b8296")},
	"stal": {"name": "Stål", "color": Color("6f9bd0")},
	"tryckkarl": {"name": "Tryckkärl", "color": Color("d8b04a")},
	"kristall": {"name": "Kristall", "color": Color("b47cff")},
	"lins": {"name": "Lins", "color": Color("9fe8ff")},
	"laser": {"name": "Laser", "color": Color("ff4f7a")},
	"navigator": {"name": "Navigator", "color": Color("ffd24a")},
	"ved": {"name": "Ved", "color": Color("b9824a")},
	"manlandare": {"name": "Månlandare", "color": Color("e8e2d0")},
	"is": {"name": "Is", "color": Color("bfe6f5")},
}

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
	# kolgrenen
	"folie": {"inputs": {"koppar": 1}, "output": "folie", "count": 1, "seconds": 2},
	"grafit": {"inputs": {"kol": 1}, "output": "grafit", "count": 1, "seconds": 2},
	"kolfiber": {"inputs": {"kol": 1}, "output": "kolfiber", "count": 1, "seconds": 3},
	"stal": {"inputs": {"metall": 2, "kol": 1}, "output": "stal", "count": 1, "seconds": 4},
	"tryckkarl": {"inputs": {"stal": 2, "kolfiber": 1}, "output": "tryckkarl", "count": 1, "seconds": 6},
	# optikgrenen: kristallen går inte att borra, den bärs fram av lärlingar
	"lins": {"inputs": {"kristall": 2}, "output": "lins", "count": 1, "seconds": 4},
	"laser": {"inputs": {"lins": 1, "kretskort": 1, "stal": 1}, "output": "laser", "count": 1, "seconds": 6},
	"navigator": {"inputs": {"laser": 1, "sensor": 1, "tryckkarl": 1}, "output": "navigator", "count": 1, "seconds": 10},
	# slutmonteringen står bara i en hall: det är här de två kundernas grenar möts
	"manlandare": {"inputs": {"sondmodul": 2, "navigator": 1, "ram": 4}, "output": "manlandare", "count": 1, "seconds": 30},
	# ritningar (alternativa recept)
	"trad_folie": {"inputs": {"folie": 1}, "output": "trad", "count": 3, "seconds": 2, "name": "Tråd av folie"},
	"motor_stal": {"inputs": {"stal": 1, "trad": 2}, "output": "motor", "count": 1, "seconds": 5, "name": "Motor (stål)"},
}

const MACHINES := {
	# Formarna är verb: `by_input` säger vad maskinen gör av varje råvara. `fixed` är utgångsläget.
	"press": {"name": "Press", "w": 1, "h": 1, "fixed": "plat", "cost": {"plat": 5},
		"by_input": {"metall": "plat", "koppar": "folie"}},
	"dragverk": {"name": "Dragverk", "w": 1, "h": 1, "fixed": "trad", "cost": {"plat": 4, "trad": 2},
		"by_input": {"koppar": "trad", "kol": "kolfiber", "folie": "trad_folie"}},
	"ugn": {"name": "Ugn", "w": 1, "h": 2, "fixed": "wafer", "cost": {"plat": 6, "trad": 4},
		"by_input": {"kisel": "wafer", "kol": "grafit"}},
	"smaltverk": {"name": "Smältverk", "w": 2, "h": 2, "fixed": "stal", "cost": {"plat": 10, "trad": 4}},
	"slipverk": {"name": "Slipverk", "w": 1, "h": 2, "fixed": "lins", "cost": {"plat": 10, "stal": 6, "kretskort": 4}},
	# hallens egen maskin: den går bara att ställa i en hall, bredvid containrarna
	"slutmontering": {"name": "Slutmontering", "w": 4, "h": 4, "fixed": "manlandare", "hall_only": true,
		"cost": {"plat": 60, "stal": 40, "motor": 20, "kretskort": 10}},
	"montering": {"name": "Montering", "w": 2, "h": 2, "fixed": "",
		"recipes": ["motor", "motor_stal", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul", "laser", "navigator"], "cost": {"plat": 6, "trad": 6}},
}

const LOGISTICS_COST := {
	"belt": {"plat": 1},
	"drill": {"plat": 8, "trad": 4},
	"splitter": {"plat": 2},
	"sorter": {"plat": 2, "kretskort": 1},
	"bridge": {"plat": 4},
	"lager": {"plat": 6},
	"matare": {"plat": 8, "motor": 1},
}
const FEEDER_CAP := 40
const LAGER_SLOTS := 20 # platser i ett lager
## Så mycket av varje vara ryggsäcken rymmer. Det som redan ligger över taket får ligga kvar,
## men mer går inte att plocka upp. Lager, flak och bärare är till för resten.
const BAG_CAP := 200
const STACK := 20 # en bunt: så många av samma vara ryms på en plats
const LAGER_CAP := LAGER_SLOTS * STACK # fullt lager med hela buntar

## Det som går att förädla för hand, i den ordning kön betas av. Värdet är vad som måste vara upplåst först.
const HAND_RECIPES := ["plat", "trad", "wafer", "folie", "grafit", "kolfiber", "stal",
	"motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul", "lins", "laser", "navigator"]
const HAND_NEEDS := {"wafer": "ugn", "folie": "recipe:folie", "grafit": "kol", "kolfiber": "kol", "stal": "smaltverk",
	"motor": "recipe:motor", "ram": "recipe:ram", "kretskort": "recipe:kretskort", "tryckkarl": "recipe:tryckkarl",
	"sensor": "recipe:sensor", "servo": "recipe:servo", "sondmodul": "recipe:sondmodul",
	"lins": "slipverk", "laser": "recipe:laser", "navigator": "recipe:navigator"}

# el. Stolpar och kraftverk är noder i ett nät. Två noder hänger ihop om det är högst POWER_WIRE rutor
# mellan dem. En nod försörjer borrar och containrar som har någon ruta inom POWER_REACH rutor från noden.
# El är ett krav från den första förseglingen: utan el står borrar och containrar i världen still.
# Räcker elen inte går de saktare, i samma andel som elen räcker. Maskinerna på arbetsbänken drar ingen el.
const POWER := {
	"pole": {"name": "Elstolpe", "w": 1, "h": 1, "kw": 0, "cost": {"trad": 4}},
	"vind": {"name": "Vindsnurra", "w": 2, "h": 2, "kw": 40, "cost": {"plat": 2, "motor": 4, "trad": 10}},
	# vedpannan finns från det att golvet öppnas: billig el som måste matas med ved för hand
	"vedpanna": {"name": "Vedpanna", "w": 2, "h": 2, "kw": 80, "cost": {"plat": 12, "trad": 6}, "wood_ticks": 200, "wood_cap": 30},
	"kolkraft": {"name": "Kolkraftverk", "w": 2, "h": 2, "kw": 240, "cost": {"plat": 20, "stal": 10, "motor": 4, "trad": 20}},
	"sol": {"name": "Solpanel", "w": 2, "h": 2, "kw": 100, "cost": {"plat": 10, "lins": 8, "kretskort": 4, "trad": 10}},
}
## Kraftverk som eldas. De tänds bara när vinden och solen inte räcker.
const BURNERS := ["kolkraft", "vedpanna"]
const POWER_WIRE := 8
const POWER_REACH := 3
const POWER_DRILL_KW := 20
const POWER_MACHINE_KW := 10 # per maskin i containern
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
const TRUCK_REACH := 4.0 # så nära ett lager måste lastbilen stå
const CARRIER_COST := {"plat": 30, "stal": 10, "motor": 6}
const CARRIER_SLOTS := 4 # buntar på bärarens flak
const CARRIER_SPEED := 7.0 # rutor per sekund; gubben går 6, bilen kör 16
const CARRIER_ACT_TICKS := 30 # att lasta eller lossa vid ett lager
const CARRIER_MAX := 6
const CARRIER_STEPS := 80 # längsta rutten: stopp och vägpunkter
const CARRIER_LOOP_GAP := 6.0 # slutar rutten längre än så från starten kör bäraren samma väg tillbaka
const CAR_SPEED := 16.0 # rutor per sekund; gubben går 6
const CAR_R := 0.7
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
const ROBOT_MAX := 12
const ROBOT_SEEK := 6 # så långt från den visade rutan letar den ny malm av samma slag
## Ritningsstämpeln: mallar av det som står i världen, och byggplatser som lärlingarna bygger.
const TEMPLATE_SIDE := 24 # största sidan på ett markerat område
const TEMPLATE_MAX := 12
const SITE_MAX := 200
const ROBOT_BUILD_TICKS := 15
const ROBOT_CARRY := 10 # så mycket bär en lärling innan den går och lastar av
const DRILL_RATE := 30

# Malmen tar slut. `rich` är ungefär hur mycket varje ruta innehåller. Fälten nära garaget är små och
# magra, fälten längre bort är stora och rika.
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

const ORDERS := [
	{"id": 1, "text": "Tillverka 10 plåt", "kind": "count", "item": "plat", "amount": 10,
		"unlocks": ["drill"], "reward": {"plat": 10},
		"flavor": "Gå till metallfältet (WASD) och håll vänster musknapp på malmen. Gå sedan till arbetsbänken i garaget, tryck E och klicka på metalluckan."},
	{"id": 2, "text": "Tillverka 30 tråd", "kind": "count", "item": "trad", "amount": 30,
		"unlocks": ["montering", "recipe:motor", "splitter"], "reward": {"plat": 10},
		"flavor": "Borren är upplåst: ställ den på malm och dra band till bänkens luckor (på bänkens vänstra sida i garaget). Koppla dragverket inne i bänken."},
	{"id": 3, "text": "Leverera 20 motorer", "kind": "count", "item": "motor", "amount": 20,
		"unlocks": ["floor"], "reward": {"plat": 80, "trad": 40},
		"flavor": "Monteringen är upplåst. En motor = 1 plåt + 3 tråd. Led både plåt och tråd in i monteringen, och lägg ett band från den gröna pilen till Förråd. Där räknas motorerna."},
	{"id": 4, "text": "Motorer 45/min i 2 min", "kind": "flow", "item": "motor", "amount": 45, "minutes": 2,
		"unlocks": [], "reward": {"plat": 120, "trad": 80},
		"flavor": "En montering ger 12 motorer/min. Bygg inte bara fler containrar – öppna originalet på ritbordet (Tab) och ge det fler monteringar och dragverk. När du förseglar igen uppgraderas alla kopior. Forskningen (F) är öppen: där låser du upp bandbron, bilen och nya byggnader. Det som går till lastkajen är sålt, så forska fram Lagret och led en del av motorerna dit med en delare. Dem hämtar du när du ska forska."},
	{"id": 5, "text": "Kretskort 10/min i 2 min", "kind": "flow", "item": "kretskort", "amount": 10, "minutes": 2,
		"unlocks": [], "reward": {"plat": 150, "trad": 100, "kretskort": 10},
		"flavor": "Forska fram Ugnen (F). Den gör wafer av kisel. Kretskort = 1 wafer + 2 tråd."},
	{"id": 6, "text": "Sondmodul 6/min i 3 min", "kind": "flow", "item": "sondmodul", "amount": 6, "minutes": 3,
		"unlocks": [], "reward": {},
		"flavor": "Sondmodulen ska till månlandaren. Den kräver ram, två servon och en sensor. Forska fram Sensor, Servo och Sondmodul (F)."},
	{"id": 7, "text": "Månlandare 1/min i 3 min", "kind": "flow", "item": "manlandare", "amount": 1, "minutes": 3,
		"unlocks": [], "reward": {},
		"flavor": "Nu ska allt bli en farkost. Månlandare = 2 sondmoduler + 1 navigator + 4 ramar, och den sätts ihop i Slutmonteringen, som bara står i en hall. Forska fram Hallen och Slutmonteringen (F), gör Ny hall på ritbordet (Tab), ställ dina containrar och slutmonteringen där och dra band emellan. Navigatorn kommer från Bergslagets gren."},
]

## Forskningsträdet. Roten är förseglingen (beställning 3). Varje projekt betalas med varor ur ryggsäcken
## medan det är aktivt. `needs` är projektet ovanför i trädet. `unlocks` är byggnader, farkoster och recept
## som projektet låser upp. `fx` är uppgraderingar: nyckel -> värde. `when` är en upplåsning som måste
## finnas innan projektet går att starta (kolet måste vara hittat).
const RESEARCH := [
	{"id": "band1", "name": "Snabbband I", "icon": "tool:belt", "cost": {"motor": 40},
		"text": "Banden går 150/min i stället för 120.", "fx": {"belt_step": 8}},
	{"id": "band2", "name": "Snabbband II", "icon": "tool:belt", "cost": {"motor": 80, "stal": 40}, "needs": "band1",
		"text": "Banden går 240/min.", "fx": {"belt_step": 5}},
	{"id": "bro", "name": "Bandbro", "icon": "tool:bridge", "cost": {"plat": 40},
		"text": "Ny byggnad: bandbron. Band kan korsa varandra.", "fx": {}, "unlocks": ["bridge"]},
	{"id": "lager", "name": "Lager", "icon": "tool:lager", "cost": {"plat": 30, "trad": 20}, "needs": "bro",
		"text": "Ny byggnad: lagret. Det har 20 platser med en bunt om 20 av samma vara på varje. Band och lärlingar lämnar varor där, och du tar ur och lägger i för hand. Leder ett band bort från lagrets framsida lämnar det ut varorna på bandet.", "fx": {}, "unlocks": ["lager"]},
	{"id": "sorterare", "name": "Sorterare", "icon": "tool:sorter", "cost": {"kretskort": 20}, "needs": "lager",
		"text": "Ny byggnad: sorteraren. En vara går åt vänster, allt annat rakt fram.", "fx": {}, "unlocks": ["sorter"]},
	{"id": "borr1", "name": "Borr II", "icon": "tool:drill", "cost": {"motor": 30},
		"text": "Borrarna ger 45/min i stället för 30.", "fx": {"drill_rate": 45}},
	{"id": "borr2", "name": "Borr III", "icon": "tool:drill", "cost": {"motor": 60, "stal": 40}, "needs": "borr1",
		"text": "Borrarna ger 60/min.", "fx": {"drill_rate": 60}},
	{"id": "sparsam", "name": "Sparsam borrning", "icon": "item:metall", "cost": {"stal": 60}, "needs": "borr2",
		"text": "Var tredje malm kostar ingenting av fältet. Fälten räcker hälften så länge till.", "fx": {"spare": 3}},
	{"id": "verktyg", "name": "Handverktyg", "icon": "tool:select", "cost": {"plat": 40, "trad": 20}, "needs": "borr1",
		"text": "Du bryter och förädlar för hand dubbelt så fort.", "fx": {"hand": 2}},
	{"id": "stovlar", "name": "Stövlar och kikare", "icon": "tool:select", "cost": {"plat": 60, "trad": 40}, "needs": "verktyg",
		"text": "Du går en tredjedel fortare och når hälften så långt till.", "fx": {"speed": 8.0, "reach": 15.0}},
	{"id": "ugn", "name": "Ugn", "icon": "machine:ugn", "cost": {"motor": 20},
		"text": "Ny byggnad: ugnen, som gör wafer av kisel. Monteringen kan bygga kretskort och ramar.", "fx": {},
		"unlocks": ["ugn", "recipe:kretskort", "recipe:ram"]},
	{"id": "sensor", "name": "Sensor", "icon": "item:sensor", "cost": {"kretskort": 20}, "needs": "ugn",
		"text": "Nytt recept i monteringen: sensor = 1 kretskort + 1 wafer.", "fx": {}, "unlocks": ["recipe:sensor"]},
	{"id": "servo", "name": "Servo", "icon": "item:servo", "cost": {"motor": 20, "kretskort": 20}, "needs": "sensor",
		"text": "Nytt recept i monteringen: servo = 1 motor + 1 kretskort.", "fx": {}, "unlocks": ["recipe:servo"]},
	{"id": "sond", "name": "Sondmodul", "icon": "item:sondmodul", "cost": {"servo": 10, "sensor": 10}, "needs": "servo",
		"text": "Nytt recept i monteringen: sondmodul = 1 ram + 2 servon + 1 sensor.", "fx": {}, "unlocks": ["recipe:sondmodul"]},
	{"id": "smaltverk", "name": "Smältverk", "icon": "machine:smaltverk", "cost": {"motor": 30}, "when": "kol",
		"when_text": "Hitta kol först: bryt det för hand eller ställ en borr på det.",
		"text": "Ny byggnad: smältverket, som gör stål av 2 metall och 1 kol.", "fx": {}, "unlocks": ["smaltverk"]},
	{"id": "kolkraft", "name": "Kolkraftverk", "icon": "power:kolkraft", "cost": {"stal": 20, "motor": 10}, "needs": "smaltverk",
		"text": "Ny byggnad: kolkraftverket. Det eldas med kol och ger 240 kW, sex gånger så mycket som en vindsnurra.", "fx": {},
		"unlocks": ["kolkraft"]},
	{"id": "tryck", "name": "Tryckkärl", "icon": "item:tryckkarl", "cost": {"stal": 20}, "needs": "smaltverk",
		"text": "Nytt recept i monteringen: tryckkärl = 2 stål + 1 kolfiber.", "fx": {}, "unlocks": ["recipe:tryckkarl"]},
	{"id": "motorstal", "name": "Motor av stål", "icon": "item:motor", "cost": {"stal": 30}, "needs": "tryck",
		"text": "Nytt recept i monteringen: motor = 1 stål + 2 tråd.", "fx": {}, "unlocks": ["recipe:motor_stal"]},
	{"id": "folie", "name": "Tråd av folie", "icon": "item:folie", "cost": {"tryckkarl": 10}, "needs": "motorstal",
		"text": "Pressen gör folie av koppar, och dragverket drar 3 tråd av varje folie.", "fx": {},
		"unlocks": ["recipe:folie", "recipe:trad_folie"]},
	{"id": "bil", "name": "Bilen", "icon": "model:car", "cost": {"plat": 30, "trad": 20},
		"text": "Ny farkost: en bil att bygga och köra. Den går nästan tre gånger så fort som du.", "fx": {}, "unlocks": ["bil"]},
	{"id": "bil2", "name": "Starkare motor", "icon": "model:car", "cost": {"motor": 30, "stal": 10}, "needs": "bil",
		"text": "Bilen går 22 rutor i sekunden i stället för 16.", "fx": {"car_speed": 22.0}},
	{"id": "lastbil", "name": "Lastbilen", "icon": "model:car", "cost": {"motor": 30, "stal": 20}, "needs": "bil2",
		"text": "Bygg ett flak på bilen. Det rymmer 8 buntar om 20. Kör fram till ett lager och lasta på eller av utan att kliva ur.", "fx": {}, "unlocks": ["lastbil"]},
	{"id": "barare", "name": "Bäraren", "icon": "tool:robot", "cost": {"motor": 40, "stal": 30}, "needs": "lastbil",
		"text": "Ny hjälpare: bäraren. Kör en rutt mellan lager en gång i lastbilen, så kör bäraren den om och om igen med 4 buntar om 20.", "fx": {}, "unlocks": ["barare"]},
	{"id": "robot", "name": "Lärling", "icon": "tool:robot", "cost": {"plat": 40, "motor": 10},
		"text": "Ny hjälpare: lärlingen. Visa den en syssla för hand, så upprepar den den tills du säger något annat.", "fx": {},
		"unlocks": ["robot"]},
	{"id": "robot2", "name": "Snabbare lärlingar", "icon": "tool:robot", "cost": {"motor": 30, "kretskort": 10}, "needs": "robot",
		"text": "Lärlingarna går och arbetar dubbelt så fort.", "fx": {"robot_speed": 2}},
	{"id": "slipverk", "name": "Slipverk", "icon": "machine:slipverk", "cost": {"kretskort": 20, "stal": 20}, "when": "kristall",
		"when_text": "Hitta kristall först. Den går inte att borra: bryt den för hand.",
		"text": "Ny byggnad: slipverket, som slipar en lins av 2 kristall. Lärlingar bär kristallen till ett lager, och ett band från lagrets framsida tar den vidare.", "fx": {},
		"unlocks": ["slipverk"]},
	{"id": "sele", "name": "Bärsele", "icon": "tool:robot", "cost": {"lins": 10, "motor": 20}, "needs": "robot2",
		"text": "Lärlingarna bär 20 i taget i stället för 10.", "fx": {"robot_carry": 20}},
	{"id": "sol", "name": "Solpanel", "icon": "power:sol", "cost": {"lins": 20}, "needs": "slipverk",
		"text": "Ny byggnad: solpanelen. Den ger 100 kW utan bränsle.", "fx": {}, "unlocks": ["sol"]},
	{"id": "laser", "name": "Laser", "icon": "item:laser", "cost": {"lins": 20, "kretskort": 10}, "needs": "sol",
		"text": "Nytt recept i monteringen: laser = 1 lins + 1 kretskort + 1 stål.", "fx": {}, "unlocks": ["recipe:laser"]},
	{"id": "navigator", "name": "Navigator", "icon": "item:navigator", "cost": {"laser": 10, "sensor": 10}, "needs": "laser",
		"text": "Nytt recept i monteringen: navigator = 1 laser + 1 sensor + 1 tryckkärl.", "fx": {}, "unlocks": ["recipe:navigator"]},
	{"id": "ram1", "name": "Större ram I", "icon": "tool:copy", "cost": {"motor": 50, "plat": 100},
		"text": "Ritbordets ram kan bli 12 × 9 i stället för 10 × 8.", "fx": {"frame_w": 12, "frame_h": 9}},
	{"id": "ram2", "name": "Större ram II", "icon": "tool:copy", "cost": {"motor": 100, "stal": 60}, "needs": "ram1",
		"text": "Ritbordets ram kan bli 14 × 10.", "fx": {"frame_w": 14, "frame_h": 10}},
	{"id": "mall", "name": "Ritningsstämpeln", "icon": "tool:belt", "cost": {"motor": 40, "kretskort": 20}, "needs": "robot",
		"text": "Markera ett område i världen och spara det som en mall. Stämpla mallen där du vill ha den igen. Lediga lärlingar bygger den med varor ur lagren.", "fx": {}, "unlocks": ["mall"]},
	{"id": "hall", "name": "Hallen", "icon": "tool:copy", "cost": {"motor": 60, "kretskort": 30}, "needs": "ram2",
		"text": "Ny nivå: hallen. På ritbordet ställer du containrar i en ram på upp till 30 × 24 och förseglar dem till en enda byggnad. Ändrar du en container följer hallarna med.", "fx": {}, "unlocks": ["hall"]},
	{"id": "slutmontering", "name": "Slutmontering", "icon": "item:manlandare", "cost": {"sondmodul": 40, "navigator": 20}, "needs": "hall",
		"text": "Hallens egen maskin. Den sätter ihop en månlandare av 2 sondmoduler, 1 navigator och 4 ramar, och går bara att ställa i en hall bredvid containrarna som matar den.", "fx": {}, "unlocks": ["slutmontering"]},
	{"id": "frikopior", "name": "Två fria kopior", "icon": "tool:copy", "cost": {"motor": 60}, "needs": "ram1",
		"text": "Du får ställa ut två containrar utan att betala.", "fx": {"free_copies": 2}},
]

static func research_def(id: String):
	for r in RESEARCH:
		if r.id == id:
			return r
	return null

## Recept som kräver en ritning (upplåsning "recipe:<id>") innan en form byter till dem.
const GATED_VERBS := ["folie", "trad_folie"]

## Bergslagets beställningar. De öppnas när spelaren har hittat kol och löper bredvid Norrskens.
const SIDE_ORDERS := [
	{"id": 1, "text": "Leverera 20 stål", "kind": "count", "item": "stal", "amount": 20,
		"unlocks": [], "reward": {"plat": 60, "trad": 30},
		"flavor": "Forska fram Smältverket (F). Det gör stål av 2 metall och 1 kol. Ställ en borr på kolet och bygg en stållinje."},
	{"id": 2, "text": "Tryckkärl 6/min i 2 min", "kind": "flow", "item": "tryckkarl", "amount": 6, "minutes": 2,
		"unlocks": [], "reward": {"plat": 100, "trad": 60},
		"flavor": "Forska fram Tryckkärl (F). Tryckkärl = 2 stål + 1 kolfiber. Dragverket drar kolfiber av kol."},
	{"id": 3, "text": "Leverera 20 linser", "kind": "count", "item": "lins", "amount": 20,
		"unlocks": [], "reward": {"plat": 100, "stal": 40},
		"flavor": "Bergslaget vill ha optik till sina gruvor. Kristall går inte att borra. Bryt den för hand, forska fram Slipverket (F) och låt lärlingar bära kristallen till ett lager med ett band ut."},
	{"id": 4, "text": "Navigator 4/min i 2 min", "kind": "flow", "item": "navigator", "amount": 4, "minutes": 2,
		"unlocks": [], "reward": {"plat": 200, "stal": 80},
		"flavor": "Forska fram Laser och Navigator (F). Navigator = 1 laser + 1 sensor + 1 tryckkärl."},
]

## Frostvikens beställningar. De öppnas när bilen finns: isen ligger för långt bort för att gå till.
const ICE_ORDERS := [
	{"id": 1, "text": "Leverera 200 is", "kind": "count", "item": "is", "amount": 200,
		"unlocks": [], "reward": {"stal": 60, "motor": 20}, "short": "Isfältet ligger rakt norrut på kartan (M).",
		"flavor": "Is finns bara på ett ställe: långt norrut, bakom berg och sjö (kartan, M: det ljusblå fältet rakt upp från garaget). Kör dit, bryt eller borra, och frakta hem isen. Den räknas vid lastkajen: lossa i ett lager där och dra ett band till kajen."},
	{"id": 2, "text": "Is 30/min i 3 min", "kind": "flow", "item": "is", "amount": 30, "minutes": 3,
		"unlocks": [], "reward": {"stal": 120, "motor": 40}, "short": "Borrar med egen el vid isfältet, och band eller bärare hem.",
		"flavor": "Nu ska isen komma av sig själv. Borrarna där uppe behöver egen el: en stolpe når inte så långt. Sedan ett band hela vägen, eller bärare på en rutt runt berg och vatten."},
]

static func recipe_name(rid) -> String:
	if rid == null or not RECIPES.has(rid):
		return "–"
	return RECIPES[rid].get("name", item_name(RECIPES[rid].output))

const UNLOCK_NAMES := {
	"smaltverk": "Smältverk", "kol": "Kol",
	"belt": "Rullband", "drill": "Borr", "montering": "Montering", "splitter": "Delare", "floor": "Försegling",
	"ugn": "Ugn", "sorter": "Sorterare", "bridge": "Bandbro", "el": "Elförsörjning",
	"bil": "Bilen", "lager": "Lager", "kolkraft": "Kolkraftverk", "robot": "Lärling",
	"kristall": "Kristall", "slipverk": "Slipverk", "matare": "Matare", "sol": "Solpanel", "hall": "Hallen", "mall": "Ritningsstämpeln", "lastbil": "Lastbilen", "barare": "Bäraren", "slutmontering": "Slutmontering", "frostviken": "Frostviken",
}

static func item_name(it) -> String:
	return ITEM_INFO[it].name if it != null and ITEM_INFO.has(it) else "–"

static func item_color(it) -> Color:
	return ITEM_INFO[it].color if it != null and ITEM_INFO.has(it) else Color.WHITE

static func cost_label(c: Dictionary) -> String:
	var parts := []
	for it in c:
		if c[it]:
			parts.append("%d %s" % [c[it], item_name(it).to_lower()])
	return ", ".join(parts) if parts.size() > 0 else "gratis"
