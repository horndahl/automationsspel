// Alla speltal samlade på ett ställe så att de kan justeras utan att röra logiken.
// Värdena följer design/skala-design-v0.1.md, avsnitt 2, 3 och 7.

export const TPS = 20; // ticks per sekund
export const TICKS_PER_MIN = TPS * 60;
export const BELT_STEP = 10; // ticks per ruta -> 2 rutor/s -> 120/min

export type Item =
  | 'metall' | 'koppar' | 'kisel'
  | 'plat' | 'trad' | 'wafer'
  | 'motor' | 'ram' | 'kretskort' | 'sensor' | 'servo' | 'sondmodul'
  | 'kol' | 'folie' | 'grafit' | 'kolfiber' | 'stal' | 'tryckkarl';

// Nya varor läggs sist: malmkartan i gamla sparningar pekar på index i listan.
export const ITEMS: Item[] = [
  'metall', 'koppar', 'kisel', 'plat', 'trad', 'wafer',
  'motor', 'ram', 'kretskort', 'sensor', 'servo', 'sondmodul',
  'kol', 'folie', 'grafit', 'kolfiber', 'stal', 'tryckkarl',
];

export const RAW: Item[] = ['metall', 'koppar', 'kisel', 'kol'];

export const ITEM_INFO: Record<Item, { name: string; short: string; color: string }> = {
  metall: { name: 'Metall', short: 'Me', color: '#8a8f99' },
  koppar: { name: 'Koppar', short: 'Cu', color: '#c8743a' },
  kisel: { name: 'Kisel', short: 'Si', color: '#6d7fb0' },
  plat: { name: 'Plåt', short: 'Pl', color: '#c9d1dc' },
  trad: { name: 'Tråd', short: 'Tr', color: '#f0a050' },
  wafer: { name: 'Wafer', short: 'Wa', color: '#8fb3ff' },
  motor: { name: 'Motor', short: 'Mo', color: '#5cc489' },
  ram: { name: 'Ram', short: 'Ra', color: '#b0b8c4' },
  kretskort: { name: 'Kretskort', short: 'Kk', color: '#3fae5a' },
  sensor: { name: 'Sensor', short: 'Se', color: '#d65fd0' },
  servo: { name: 'Servo', short: 'Sv', color: '#e0c640' },
  sondmodul: { name: 'Sondmodul', short: 'SM', color: '#ff6a6a' },
  kol: { name: 'Kol', short: 'Ko', color: '#6e7480' },
  folie: { name: 'Folie', short: 'Fo', color: '#e8a070' },
  grafit: { name: 'Grafit', short: 'Gr', color: '#a0a6b0' },
  kolfiber: { name: 'Kolfiber', short: 'Kf', color: '#5b8296' },
  stal: { name: 'Stål', short: 'St', color: '#6f9bd0' },
  tryckkarl: { name: 'Tryckkärl', short: 'Tk', color: '#d8b04a' },
};

export type RecipeId =
  | 'plat' | 'trad' | 'wafer'
  | 'motor' | 'ram' | 'kretskort' | 'sensor' | 'servo' | 'sondmodul'
  | 'folie' | 'grafit' | 'kolfiber' | 'stal' | 'tryckkarl' | 'trad_folie' | 'motor_stal';

export interface Recipe {
  id: RecipeId;
  inputs: Partial<Record<Item, number>>;
  output: Item;
  count: number;
  seconds: number;
  /** Eget namn för ritningar (alternativa recept). */
  name?: string;
}

export const RECIPES: Record<RecipeId, Recipe> = {
  plat: { id: 'plat', inputs: { metall: 1 }, output: 'plat', count: 1, seconds: 2 },
  trad: { id: 'trad', inputs: { koppar: 1 }, output: 'trad', count: 2, seconds: 2 },
  wafer: { id: 'wafer', inputs: { kisel: 2 }, output: 'wafer', count: 1, seconds: 4 },
  motor: { id: 'motor', inputs: { plat: 1, trad: 3 }, output: 'motor', count: 1, seconds: 5 },
  ram: { id: 'ram', inputs: { plat: 2 }, output: 'ram', count: 1, seconds: 3 },
  kretskort: { id: 'kretskort', inputs: { wafer: 1, trad: 2 }, output: 'kretskort', count: 1, seconds: 4 },
  sensor: { id: 'sensor', inputs: { kretskort: 1, wafer: 1 }, output: 'sensor', count: 1, seconds: 6 },
  servo: { id: 'servo', inputs: { motor: 1, kretskort: 1 }, output: 'servo', count: 1, seconds: 6 },
  sondmodul: { id: 'sondmodul', inputs: { ram: 1, servo: 2, sensor: 1 }, output: 'sondmodul', count: 1, seconds: 10 },
  // kolgrenen
  folie: { id: 'folie', inputs: { koppar: 1 }, output: 'folie', count: 1, seconds: 2 },
  grafit: { id: 'grafit', inputs: { kol: 1 }, output: 'grafit', count: 1, seconds: 2 },
  kolfiber: { id: 'kolfiber', inputs: { kol: 1 }, output: 'kolfiber', count: 1, seconds: 3 },
  stal: { id: 'stal', inputs: { metall: 2, kol: 1 }, output: 'stal', count: 1, seconds: 4 },
  tryckkarl: { id: 'tryckkarl', inputs: { stal: 2, kolfiber: 1 }, output: 'tryckkarl', count: 1, seconds: 6 },
  // ritningar (alternativa recept)
  trad_folie: { id: 'trad_folie', inputs: { folie: 1 }, output: 'trad', count: 3, seconds: 2, name: 'Tråd av folie' },
  motor_stal: { id: 'motor_stal', inputs: { stal: 1, trad: 2 }, output: 'motor', count: 1, seconds: 5, name: 'Motor (stål)' },
};

export const recipeName = (id: RecipeId) => RECIPES[id].name ?? ITEM_INFO[RECIPES[id].output].name;

/** Recept som kräver en ritning (upplåsningen `recipe:<id>`) innan en form byter till dem. */
export const GATED_VERBS: RecipeId[] = ['folie', 'trad_folie'];

export type MachineType = 'press' | 'dragverk' | 'ugn' | 'smaltverk' | 'montering';

export interface MachineDef {
  name: string;
  w: number; // bredd när rot = N
  h: number;
  fixedRecipe?: RecipeId;
  recipes?: RecipeId[];
  /** Formarna är verb: vad maskinen gör av varje råvara. `fixedRecipe` är utgångsläget. */
  byInput?: Partial<Record<Item, RecipeId>>;
  cost: Partial<Record<Item, number>>;
}

export const MACHINES: Record<MachineType, MachineDef> = {
  press: { name: 'Press', w: 1, h: 1, fixedRecipe: 'plat', cost: { plat: 5 }, byInput: { metall: 'plat', koppar: 'folie' } },
  dragverk: { name: 'Dragverk', w: 1, h: 1, fixedRecipe: 'trad', cost: { plat: 4, trad: 2 },
    byInput: { koppar: 'trad', kol: 'kolfiber', folie: 'trad_folie' } },
  ugn: { name: 'Ugn', w: 1, h: 2, fixedRecipe: 'wafer', cost: { plat: 6, trad: 4 }, byInput: { kisel: 'wafer', kol: 'grafit' } },
  smaltverk: { name: 'Smältverk', w: 2, h: 2, fixedRecipe: 'stal', cost: { plat: 10, trad: 4 } },
  montering: {
    name: 'Montering', w: 2, h: 2,
    recipes: ['motor', 'motor_stal', 'ram', 'kretskort', 'tryckkarl', 'sensor', 'servo', 'sondmodul'],
    cost: { plat: 6, trad: 6 },
  },
};

export const LOGISTICS_COST = {
  belt: { plat: 1 } as Partial<Record<Item, number>>,
  drill: { plat: 8, trad: 4 } as Partial<Record<Item, number>>,
  splitter: { plat: 2 } as Partial<Record<Item, number>>,
  sorter: { plat: 2, kretskort: 1 } as Partial<Record<Item, number>>,
  bridge: { plat: 4 } as Partial<Record<Item, number>>,
};

// Bänken
export const BENCH_W = 10;
export const BENCH_H = 8;
export const HATCH_CAP = 50; // luckorna på bänken fylls av gubben eller av band
export const HATCH_START = 0;

// Världen (v0.2)
// Världen sträcker sig västerut, norrut och söderut från garaget. Lastkajen ligger kvar vid östra kanten,
// och allt som byggdes i den gamla världen (0..56, 0..36) står kvar där det stod.
export const WORLD_X0 = -104;
export const WORLD_Y0 = -48;
export const WORLD_W = 160;
export const WORLD_H = 132;
export const WORLD_X1 = WORLD_X0 + WORLD_W;
export const WORLD_Y1 = WORLD_Y0 + WORLD_H;
export const inWorld = (x: number, y: number, w = 1, h = 1) => x >= WORLD_X0 && y >= WORLD_Y0 && x + w <= WORLD_X1 && y + h <= WORLD_Y1;
export const FLOOR_W = WORLD_W;
export const FLOOR_H = WORLD_H;
export const WORKBENCH_POS = { x: 10, y: 12 }; // bänken i världen är 5x4 (halva bänkens ram)
export const GARAGE = { x: 6, y: 8, w: 14, h: 12 };
export const DELIVERY = { x: 52, y: 16, w: 2, h: 4 }; // lastkajen till Norrsken
export const PLAYER_START = { x: 12.5, y: 18.5 };
export const PLAYER_SPEED = 6; // rutor per sekund
export const REACH = 10; // rutor
export const MINE_TICKS = 12; // 0,6 s per malm för hand
export const DRILL_RATE = 30; // per minut

/** Malmen tar slut. `rich` är ungefär hur mycket varje ruta innehåller. */
export interface OrePatch { item: Item; cx: number; cy: number; r: number; rich: number }
export const ORE_PATCHES: OrePatch[] = [
  { item: 'metall', cx: 27, cy: 9, r: 4.2, rich: 150 },
  { item: 'koppar', cx: 28, cy: 26, r: 4.2, rich: 150 },
  { item: 'kisel', cx: 42, cy: 9, r: 3.8, rich: 150 },
  { item: 'metall', cx: 44, cy: 29, r: 3.2, rich: 150 },
  { item: 'koppar', cx: 8, cy: 30, r: 3.0, rich: 150 },
  { item: 'kol', cx: 16, cy: 3, r: 3.0, rich: 150 },
  { item: 'kol', cx: 37, cy: 31.5, r: 2.6, rich: 150 },
  // mellanfälten
  { item: 'metall', cx: -12, cy: 14, r: 5.5, rich: 400 },
  { item: 'metall', cx: 20, cy: -30, r: 5.0, rich: 400 },
  { item: 'koppar', cx: -10, cy: 44, r: 5.5, rich: 400 },
  { item: 'koppar', cx: 30, cy: 66, r: 5.0, rich: 400 },
  { item: 'kisel', cx: -25, cy: -12, r: 5.0, rich: 400 },
  { item: 'kisel', cx: 44, cy: -28, r: 4.5, rich: 400 },
  { item: 'kol', cx: -30, cy: 30, r: 5.0, rich: 400 },
  { item: 'kol', cx: 5, cy: 60, r: 4.5, rich: 400 },
  // de stora fälten långt bort
  { item: 'metall', cx: -48, cy: -20, r: 7.0, rich: 700 },
  { item: 'metall', cx: -80, cy: 50, r: 8.0, rich: 900 },
  { item: 'koppar', cx: -55, cy: 20, r: 7.0, rich: 700 },
  { item: 'koppar', cx: -85, cy: -25, r: 8.0, rich: 900 },
  { item: 'kisel', cx: -65, cy: 64, r: 7.0, rich: 700 },
  { item: 'kisel', cx: -95, cy: 10, r: 7.0, rich: 900 },
  { item: 'kol', cx: -70, cy: -5, r: 6.5, rich: 700 },
  { item: 'kol', cx: -40, cy: 72, r: 7.0, rich: 900 },
];

// Mätning vid försegling
export const MEASURE_TICKS = 12000; // 10 minuter
export const MEASURE_WARMUP = 2400; // 2 minuter räknas inte
export const FLOW_BUFFER_SECONDS = 10;

// Beställningar
export type Unlock =
  | 'belt' | 'drill' | 'montering' | 'splitter' | 'floor' | 'ugn' | 'sorter' | 'bridge' | 'kol' | 'smaltverk'
  | `recipe:${RecipeId}`;

export interface Order {
  id: number;
  text: string;
  kind: 'count' | 'flow';
  item: Item;
  amount: number; // antal, eller per minut
  minutes?: number; // hur länge flödet ska hållas
  unlocks: Unlock[];
  reward: Partial<Record<Item, number>>;
  flavor: string;
}

export const ORDERS: Order[] = [
  { id: 1, text: 'Tillverka 10 plåt', kind: 'count', item: 'plat', amount: 10,
    unlocks: ['drill'], reward: { plat: 10 },
    flavor: 'Gå till metallfältet (WASD) och håll vänster musknapp på malmen. Gå sedan till arbetsbänken i garaget, tryck E och klicka på metalluckan.' },
  { id: 2, text: 'Tillverka 30 tråd', kind: 'count', item: 'trad', amount: 30,
    unlocks: ['montering', 'recipe:motor', 'splitter'], reward: { plat: 10 },
    flavor: 'Borren låst upp: ställ den på malm och dra band till bänkens luckor (pilarna på bänkens vänstra sida). Koppla dragverket inne i bänken.' },
  { id: 3, text: 'Leverera 20 motorer', kind: 'count', item: 'motor', amount: 20,
    unlocks: ['floor', 'bridge'], reward: { plat: 80, trad: 40 },
    flavor: 'Monteringsstationen låst upp. En motor = 1 plåt + 3 tråd.' },
  { id: 4, text: 'Motorer 45/min i 2 min', kind: 'flow', item: 'motor', amount: 45, minutes: 2,
    unlocks: ['ugn', 'recipe:kretskort', 'recipe:ram', 'recipe:sensor'], reward: { plat: 120, trad: 80 },
    flavor: 'En montering ger 12 motorer/min. Bygg inte bara fler containrar – gå in i originalet (Tab) och ge det fler monteringar och dragverk. När du förseglar igen uppgraderas alla kopior på en gång. Varje container behöver metall, koppar och en väg till lastkajen i öster; där banden måste korsa varandra lägger du en bandbro på bandet och drar det andra bandet rakt igenom.' },
  { id: 5, text: 'Kretskort 10/min i 2 min', kind: 'flow', item: 'kretskort', amount: 10, minutes: 2,
    unlocks: ['recipe:servo', 'recipe:sondmodul', 'sorter'], reward: { plat: 150, trad: 100, kretskort: 10 },
    flavor: 'Ugnen gör wafer av kisel. Kretskort = 1 wafer + 2 tråd.' },
  { id: 6, text: 'Sondmodul 6/min i 3 min', kind: 'flow', item: 'sondmodul', amount: 6, minutes: 3,
    unlocks: [], reward: {},
    flavor: 'Sondmodulen ska till månlandaren. Den kräver ram, två servon och en sensor.' },
];

/** Bergslagets beställningar. De öppnas när spelaren har hittat kol och löper bredvid Norrskens. */
export const SIDE_ORDERS: Order[] = [
  { id: 1, text: 'Leverera 20 stål', kind: 'count', item: 'stal', amount: 20,
    unlocks: ['recipe:tryckkarl', 'recipe:motor_stal'], reward: { plat: 60, trad: 30 },
    flavor: 'Smältverket gör stål av 2 metall och 1 kol. Ställ en borr på kolet och bygg en stållinje.' },
  { id: 2, text: 'Tryckkärl 6/min i 2 min', kind: 'flow', item: 'tryckkarl', amount: 6, minutes: 2,
    unlocks: ['recipe:folie', 'recipe:trad_folie'], reward: { plat: 100, trad: 60 },
    flavor: 'Tryckkärl = 2 stål + 1 kolfiber. Dragverket drar kolfiber av kol. Ritningen Motor (stål) finns nu i monteringen: 1 stål + 2 tråd.' },
];

/** Forskning. Varje projekt betalas med varor ur ryggsäcken medan det är aktivt. */
export interface ResearchDef {
  id: string;
  track: 'Logistik' | 'Utvinning' | 'Skala';
  name: string;
  cost: Partial<Record<Item, number>>;
  needs?: string;
  text: string;
  fx: Record<string, number>;
}

export const RESEARCH: ResearchDef[] = [
  { id: 'band1', track: 'Logistik', name: 'Snabbband I', cost: { motor: 40 },
    text: 'Banden går 150/min i stället för 120.', fx: { beltStep: 8 } },
  { id: 'band2', track: 'Logistik', name: 'Snabbband II', cost: { motor: 80, stal: 40 }, needs: 'band1',
    text: 'Banden går 240/min.', fx: { beltStep: 5 } },
  { id: 'stovlar', track: 'Logistik', name: 'Stövlar och kikare', cost: { plat: 60, trad: 40 },
    text: 'Du går en tredjedel fortare och når hälften så långt till.', fx: { speed: 8, reach: 15 } },
  { id: 'verktyg', track: 'Utvinning', name: 'Handverktyg', cost: { plat: 40, trad: 20 },
    text: 'Du bryter och förädlar för hand dubbelt så fort.', fx: { hand: 2 } },
  { id: 'borr1', track: 'Utvinning', name: 'Borr II', cost: { motor: 30 },
    text: 'Borrarna ger 45/min i stället för 30.', fx: { drillRate: 45 } },
  { id: 'borr2', track: 'Utvinning', name: 'Borr III', cost: { motor: 60, stal: 40 }, needs: 'borr1',
    text: 'Borrarna ger 60/min.', fx: { drillRate: 60 } },
  { id: 'sparsam', track: 'Utvinning', name: 'Sparsam borrning', cost: { stal: 60 },
    text: 'Var tredje malm kostar ingenting av fältet. Fälten räcker hälften så länge till.', fx: { spare: 3 } },
  { id: 'ram1', track: 'Skala', name: 'Större ram I', cost: { motor: 50, plat: 100 },
    text: 'Ritbordets ram kan bli 12 × 9 i stället för 10 × 8.', fx: { frameW: 12, frameH: 9 } },
  { id: 'ram2', track: 'Skala', name: 'Större ram II', cost: { motor: 100, stal: 60 }, needs: 'ram1',
    text: 'Ritbordets ram kan bli 14 × 10.', fx: { frameW: 14, frameH: 10 } },
  { id: 'frikopior', track: 'Skala', name: 'Två fria kopior', cost: { motor: 60 },
    text: 'Du får ställa ut två containrar utan att betala.', fx: { freeCopies: 2 } },
];

export const researchDef = (id: string | undefined) => RESEARCH.find((r) => r.id === id);
