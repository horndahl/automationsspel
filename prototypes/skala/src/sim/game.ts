import {
  BENCH_H, BENCH_W, DELIVERY, DRILL_RATE, BELT_STEP, ITEM_INFO, HATCH_CAP, HATCH_START, ITEMS, RESEARCH, researchDef, inWorld,
  WORLD_X0, WORLD_X1, WORLD_Y0, WORLD_Y1,
  GATED_VERBS, MACHINES, MINE_TICKS, RECIPES, SIDE_ORDERS, TPS, ORDERS, ORE_PATCHES, PLAYER_SPEED, PLAYER_START, REACH, TICKS_PER_MIN,
  WORKBENCH_POS, WORLD_H, WORLD_W,
  type Item, type MachineType, type RecipeId, type Unlock,
} from './balance';
import { benchPortCell, boxSize, boxPorts, edgeLength, portCollisions, rotatedSize } from './geometry';
import {
  addEntity, cellIndex, emptyFlow, entityAt, isFree, makeBelt, makeBridge, makeDrill, makeInstance,
  makeMachine, makeSink, makeWorkbench, makeSorter, makeSource, makeSplitter, newGrid, removeEntity, tickGrid, touch, tuning, verbLocks,
  type TickCtx,
} from './grid';
import { addCost, cleanCopy, costDiff, entityCost, measure, type Cost } from './module';
import {
  opposite, portId,
  type BridgeE, type Dir, type DrillE, type Entity, type Grid, type InstanceE, type ModuleDef, type ModuleVersion, type PortDef,
  type SinkE, type SourceE, type WorkbenchE,
} from './types';

export type View = 'bench' | 'floor';
export type Tool =
  | { kind: 'select' }
  | { kind: 'remove' }
  | { kind: 'belt' }
  | { kind: 'splitter' }
  | { kind: 'bridge' }
  | { kind: 'drill' }
  | { kind: 'sorter'; filter: Item }
  | { kind: 'machine'; mtype: MachineType; recipe?: RecipeId }
  | { kind: 'inport'; item: Item }
  | { kind: 'outport' }
  | { kind: 'copy'; moduleId: string };

export interface LogEvent { t: number; ms: number; type: string; data?: Record<string, unknown> }

export interface GameState {
  saveVersion: 2;
  tick: number;
  playMs: number;
  phase: View;
  store: Cost;
  unlocks: Unlock[];
  orderIdx: number;
  orderCount: number;
  flowHold: number;
  /** Bergslagets beställningar (kolgrenen). Saknas i äldre sparningar. */
  sideIdx?: number;
  sideCount?: number;
  sideHold?: number;
  flowBuckets: Partial<Record<Item, number[]>>;
  flowCur: Partial<Record<Item, number>>;
  bench: {
    frame: { w: number; h: number };
    grid: Grid;
    ports: PortDef[];
    editing: string | null;
    name: string;
  };
  benchHist: { tick: number; counts: Record<string, number> }[];
  floor: Grid;
  library: ModuleDef[];
  nextModuleId: number;
  player: { x: number; y: number; facing: number; walking: boolean; anim: number };
  /** Malm som gubben bryter just nu (sätts av gränssnittet medan musknappen hålls nere). */
  mining: { x: number; y: number; prog: number; count: number } | null;
  minedTotal: number;
  /** Handförädling: recept -> antal kvar i kön (sparas inte). */
  craft?: Partial<Record<'plat' | 'trad', number>>;
  craftProg?: number;
  ore: number[]; // index i ITEMS per ruta, -1 = ingen malm (räknas fram, se generateOre)
  /** Uttagen malm per ruta (nyckel = rutans index i `ore`). */
  oreUsed?: Record<number, number>;
  researchDone?: string[];
  researchActive?: string;
  researchPaid?: Partial<Record<Item, number>>;
  freeCopies: number;
  records: { bestRate: number; minArea: number | null; minCost: number | null };
  log: LogEvent[];
  lastActionMs: number;
  messages: { text: string; tick: number }[];
}

// ---------- uppstart ----------

export const DEFAULT_PORTS: PortDef[] = [
  { edge: 3, offset: 1, dir: 'in', item: 'metall' },
  { edge: 3, offset: 3, dir: 'in', item: 'koppar' },
  { edge: 3, offset: 5, dir: 'in', item: 'kisel' },
  { edge: 1, offset: 3, dir: 'out', item: null },
];


export function newGame(): GameState {
  const s: GameState = {
    saveVersion: 2, tick: 0, playMs: 0, phase: 'bench', store: {}, unlocks: ['belt'],
    orderIdx: 0, orderCount: 0, flowHold: 0, flowBuckets: {}, flowCur: {},
    bench: { frame: { w: BENCH_W, h: BENCH_H }, grid: newGrid(), ports: DEFAULT_PORTS.map((p) => ({ ...p })), editing: null, name: '' },
    benchHist: [],
    floor: newGrid(), library: [], nextModuleId: 1, freeCopies: 0,
    player: { x: PLAYER_START.x, y: PLAYER_START.y, facing: 0, walking: false, anim: 0 },
    mining: null, minedTotal: 0, ore: generateOre(),
    records: { bestRate: 0, minArea: null, minCost: null },
    log: [], lastActionMs: 0, messages: [],
  };
  // Startpaket: metallucka -> press -> Förråd är kopplat. Dragverket står okopplat.
  const E: Dir = 1, S: Dir = 2;
  addEntity(s.bench.grid, makeBelt(0, 1, E));
  addEntity(s.bench.grid, makeBelt(1, 1, E));
  addEntity(s.bench.grid, makeMachine('press', 2, 1, E));
  for (let x = 3; x <= 8; x++) addEntity(s.bench.grid, makeBelt(x, 1, E));
  addEntity(s.bench.grid, makeBelt(9, 1, S));
  addEntity(s.bench.grid, makeBelt(9, 2, S));
  addEntity(s.bench.grid, makeBelt(9, 3, E));
  addEntity(s.bench.grid, makeMachine('dragverk', 2, 3, E));
  syncBenchPorts(s);
  buildWorld(s);
  say(s, ORDERS[0].flavor);
  return s;
}

export function say(s: GameState, text: string) {
  s.messages.push({ text, tick: s.tick });
  if (s.messages.length > 6) s.messages.shift();
}

// ---------- logg ----------

const ACTIONS = new Set([
  'build', 'remove', 'load', 'seal', 'reseal', 'copy_placed', 'copy_removed', 'port', 'frame',
  'recipe', 'open_module', 'new_design', 'insyn',
]);

export function logEvent(s: GameState, type: string, data?: Record<string, unknown>) {
  if (ACTIONS.has(type)) {
    const gap = s.playMs - s.lastActionMs;
    if (s.lastActionMs > 0 && gap > 120000) s.log.push({ t: s.tick, ms: s.playMs, type: 'idle', data: { seconds: Math.round(gap / 1000) } });
    s.lastActionMs = s.playMs;
  }
  s.log.push({ t: s.tick, ms: s.playMs, type, data });
}

// ---------- kontext ----------

export function getVersion(s: GameState, moduleId: string, version: number): ModuleVersion | undefined {
  return s.library.find((m) => m.id === moduleId)?.versions[version - 1];
}
export const getModule = (s: GameState, id: string) => s.library.find((m) => m.id === id);

export function ctxFor(s: GameState): TickCtx {
  return {
    getVersion: (id, v) => getVersion(s, id, v),
    onDeliver: (sink, item) => onDeliver(s, sink, item),
    drillTake: (e) => drillTake(s, e),
    workbenchAccept: (wb, x, y, item, dir) => workbenchAccept(s, wb, x, y, item, dir),
  };
}

export const hasUnlock = (s: GameState, u: Unlock) => s.unlocks.includes(u);
export const benchIsLive = (s: GameState) => s.phase === 'bench';

// ---------- portar på bänken ----------

/** Bygg om källor och sänkor för bänkens portar efter fas och ram. */
export function syncBenchPorts(s: GameState) {
  const g = s.bench.grid;
  const oldStock = new Map<string, number>();
  for (const e of g.entities.slice()) {
    if (e.kind === 'source' || e.kind === 'sink') {
      if (e.kind === 'source' && e.portId) oldStock.set(e.portId, e.stock);
      removeEntity(g, e.id);
    }
  }
  const live = benchIsLive(s);
  for (const p of s.bench.ports) {
    const c = benchPortCell(p, s.bench.frame);
    const id = portId(p);
    if (p.dir === 'in' && p.item) {
      if (live) addEntity<SourceE>(g, makeSource(c.x, c.y, opposite(p.edge), p.item, 'hatch', 0, HATCH_CAP, oldStock.get(id) ?? HATCH_START, id));
      else addEntity<SourceE>(g, makeSource(c.x, c.y, opposite(p.edge), p.item, 'test', 0, 0, 0, id));
    } else if (p.dir === 'out') {
      addEntity<SinkE>(g, makeSink(c.x, c.y, p.edge, live ? 'store' : 'trash', id));
    }
  }
  s.benchHist = [];
}

// ---------- världen ----------

function hash(x: number, y: number) {
  let h = (x * 374761393 + y * 668265263) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

const oreIdx = (x: number, y: number) => (y - WORLD_Y0) * WORLD_W + (x - WORLD_X0);

function eachOreCell(fn: (x: number, y: number, p: (typeof ORE_PATCHES)[number]) => void) {
  for (const p of ORE_PATCHES) {
    const r = Math.ceil(p.r + 2);
    for (let y = Math.max(WORLD_Y0, Math.floor(p.cy - r)); y < Math.min(WORLD_Y1, Math.ceil(p.cy + r)); y++) {
      for (let x = Math.max(WORLD_X0, Math.floor(p.cx - r)); x < Math.min(WORLD_X1, Math.ceil(p.cx + r)); x++) {
        const d = Math.hypot(x + 0.5 - p.cx, y + 0.5 - p.cy);
        if (d < p.r + (hash(x, y) - 0.5) * 1.6) fn(x, y, p);
      }
    }
  }
}

export function generateOre(): number[] {
  const ore = new Array(WORLD_W * WORLD_H).fill(-1);
  eachOreCell((x, y, p) => { ore[oreIdx(x, y)] = ITEMS.indexOf(p.item); });
  return ore;
}

/** Hur mycket varje malmruta innehåller från början. Räknas fram en gång; det är samma för alla spel. */
let oreCapCache: number[] | null = null;
function oreCap(): number[] {
  if (oreCapCache) return oreCapCache;
  const cap = new Array(WORLD_W * WORLD_H).fill(0);
  eachOreCell((x, y, p) => { cap[oreIdx(x, y)] = Math.floor(p.rich * (0.75 + 0.5 * hash(x + 7, y + 3))); });
  oreCapCache = cap;
  return cap;
}

export function oreLeft(s: GameState, x: number, y: number): number {
  if (!inWorld(x, y)) return 0;
  const i = oreIdx(x, y);
  return Math.max(0, oreCap()[i] - (s.oreUsed?.[i] ?? 0));
}

/** Malmen i rutan som den var från början, även om den är slut. */
export function oreKind(s: GameState, x: number, y: number): Item | null {
  if (!inWorld(x, y)) return null;
  const i = s.ore[oreIdx(x, y)];
  return i >= 0 ? ITEMS[i] : null;
}

/** Malmen i rutan, eller null om där aldrig fanns någon eller om den är slut. */
export function oreAt(s: GameState, x: number, y: number): Item | null {
  return oreLeft(s, x, y) > 0 ? oreKind(s, x, y) : null;
}

function takeOre(s: GameState, x: number, y: number) {
  const i = oreIdx(x, y);
  s.oreUsed ??= {};
  s.oreUsed[i] = (s.oreUsed[i] ?? 0) + 1;
}

/** Borren tar en malm ur rutorna under sig. Falskt när alla är tomma; då stannar borren. */
function drillTake(s: GameState, e: DrillE): boolean {
  const spare = fx(s, 'spare', 0);
  e.n = (e.n ?? 0) + 1;
  for (let dy = 0; dy < e.h; dy++) for (let dx = 0; dx < e.w; dx++) {
    if (oreKind(s, e.x + dx, e.y + dy) === e.item && oreLeft(s, e.x + dx, e.y + dy) > 0) {
      if (spare <= 0 || e.n % spare !== 0) takeOre(s, e.x + dx, e.y + dy);
      return true;
    }
  }
  e.empty = true;
  say(s, `En borr på ${e.item ? ITEM_INFO[e.item].name.toLowerCase() : 'malm'} har tömt sitt fält. Flytta den till ny malm.`);
  return false;
}

// ---------- forskning ----------

/** Värdet på en effekt från klar forskning. Senast klara projekt med nyckeln vinner. */
export function fx(s: GameState, key: string, fallback: number): number {
  let v = fallback;
  for (const r of RESEARCH) if (s.researchDone?.includes(r.id) && key in r.fx) v = r.fx[key];
  return v;
}

export const researchOpen = (s: GameState) => s.phase === 'floor';

export function researchState(s: GameState, id: string): 'done' | 'active' | 'open' | 'locked' {
  if (s.researchDone?.includes(id)) return 'done';
  if (s.researchActive === id) return 'active';
  const r = researchDef(id);
  if (!r || (r.needs && !s.researchDone?.includes(r.needs))) return 'locked';
  return 'open';
}

export function startResearch(s: GameState, id: string): string | null {
  if (!researchOpen(s)) return 'Forskningen öppnar när du har förseglat din första container.';
  const st = researchState(s, id);
  if (st === 'done') return null;
  if (st === 'locked') return `Forska fram ${researchDef(researchDef(id)?.needs)?.name ?? 'föregående steg'} först.`;
  if (s.researchActive !== id) {
    s.researchActive = id;
    s.researchPaid = {};
    logEvent(s, 'research_start', { id });
  }
  return null;
}

export function stopResearch(s: GameState) {
  s.store = addCost(s.store, s.researchPaid ?? {}); // det som redan är betalt går tillbaka
  s.researchActive = undefined;
  s.researchPaid = {};
}

export function researchProgress(s: GameState): number {
  const r = researchDef(s.researchActive);
  if (!r) return 0;
  let need = 0, paid = 0;
  for (const [it, n] of Object.entries(r.cost) as [Item, number][]) { need += n; paid += s.researchPaid?.[it] ?? 0; }
  return paid / Math.max(1, need);
}

function tickResearch(s: GameState) {
  const r = researchDef(s.researchActive);
  if (!r) return;
  s.researchPaid ??= {};
  let done = true;
  for (const [it, need] of Object.entries(r.cost) as [Item, number][]) {
    const left = need - (s.researchPaid[it] ?? 0);
    if (left <= 0) continue;
    const n = Math.min(left, 2, Math.floor(s.store[it] ?? 0));
    if (n > 0) {
      s.store[it] = (s.store[it] ?? 0) - n;
      s.researchPaid[it] = (s.researchPaid[it] ?? 0) + n;
    }
    if (left - n > 0) done = false;
  }
  if (done) {
    (s.researchDone ??= []).push(r.id);
    s.researchActive = undefined;
    s.researchPaid = {};
    if (r.fx.freeCopies) s.freeCopies += r.fx.freeCopies;
    logEvent(s, 'research_done', { id: r.id });
    say(s, `Forskningen är klar: ${r.name}. ${r.text}`);
  }
}

export const maxFrame = (s: GameState) => ({ w: fx(s, 'frameW', BENCH_W), h: fx(s, 'frameH', BENCH_H) });
export const reach = (s: GameState) => fx(s, 'reach', REACH);
export const mineTicks = (s: GameState) => Math.max(1, Math.floor(MINE_TICKS / fx(s, 'hand', 1)));

function buildWorld(s: GameState) {
  s.floor = newGrid();
  addEntity<WorkbenchE>(s.floor, makeWorkbench(WORKBENCH_POS.x, WORKBENCH_POS.y, 5, 4));
  const d = addEntity<SinkE>(s.floor, makeSink(DELIVERY.x, DELIVERY.y, 1, 'store'));
  d.w = DELIVERY.w; d.h = DELIVERY.h;
  touch(s.floor);
}

export const workbench = (s: GameState) => s.floor.entities.find((e): e is WorkbenchE => e.kind === 'workbench')!;

/** Bänkens portar som de sitter på arbetsbänken i världen. */
export function workbenchPorts(s: GameState) {
  const wb = workbench(s);
  return boxPorts(s.bench.frame, s.bench.ports, 0).map((p) => ({ ...p, ax: wb.x + p.cx, ay: wb.y + p.cy }));
}

function workbenchAccept(s: GameState, _wb: WorkbenchE, x: number, y: number, item: Item, dir: Dir) {
  if (s.phase !== 'bench') return false; // efter förseglingen är bänken ett ritbord
  for (const p of workbenchPorts(s)) {
    if (p.dir !== 'in' || p.ax !== x || p.ay !== y || p.outward !== opposite(dir) || p.item !== item) continue;
    const src = s.bench.grid.entities.find((e): e is SourceE => e.kind === 'source' && e.portId === p.id);
    if (!src || src.stock >= src.cap) return false;
    src.stock++;
    return true;
  }
  return false;
}

// ---------- gubben ----------

const SOLID = new Set(['drill', 'instance', 'workbench', 'sink']);

function blocked(s: GameState, px: number, py: number) {
  const r = 0.3;
  if (px - r < WORLD_X0 || py - r < WORLD_Y0 || px + r > WORLD_X1 || py + r > WORLD_Y1) return true;
  const idx = cellIndex(s.floor);
  for (const [cx, cy] of [[px - r, py - r], [px + r, py - r], [px - r, py + r], [px + r, py + r]]) {
    const e = idx.get(`${Math.floor(cx)},${Math.floor(cy)}`);
    if (e && SOLID.has(e.kind)) return true;
  }
  return false;
}

/** Flytta gubben. dx/dy är riktningen (-1..1), dt i sekunder. */
export function movePlayer(s: GameState, dx: number, dy: number, dt: number) {
  const p = s.player;
  const len = Math.hypot(dx, dy);
  if (len === 0) { p.walking = false; return; }
  const step = fx(s, 'speed', PLAYER_SPEED) * dt;
  const nx = p.x + (dx / len) * step;
  const ny = p.y + (dy / len) * step;
  if (!blocked(s, nx, p.y)) p.x = nx;
  if (!blocked(s, p.x, ny)) p.y = ny;
  p.facing = Math.atan2(dy, dx);
  p.walking = true;
  p.anim += step;
}

export function inReach(s: GameState, x: number, y: number, w = 1, h = 1) {
  return Math.hypot(x + w / 2 - s.player.x, y + h / 2 - s.player.y) <= reach(s);
}

function coversPlayer(s: GameState, x: number, y: number, w: number, h: number) {
  const r = 0.3, p = s.player;
  return p.x + r > x && p.x - r < x + w && p.y + r > y && p.y - r < y + h;
}

export function nearWorkbench(s: GameState) {
  const wb = workbench(s);
  const cx = Math.max(wb.x, Math.min(s.player.x, wb.x + wb.w));
  const cy = Math.max(wb.y, Math.min(s.player.y, wb.y + wb.h));
  return Math.hypot(cx - s.player.x, cy - s.player.y) <= 2.5;
}

/** Gränssnittet anropar med rutan under musen medan knappen hålls, eller null. */
export function setMining(s: GameState, cell: { x: number; y: number } | null): string | null {
  if (!cell) { s.mining = null; return null; }
  if (!oreAt(s, cell.x, cell.y)) { s.mining = null; return null; }
  if (entityAt(s.floor, cell.x, cell.y)) { s.mining = null; return null; }
  if (!inReach(s, cell.x, cell.y)) { s.mining = null; return 'För långt bort – gå närmare.'; }
  if (!s.mining || s.mining.x !== cell.x || s.mining.y !== cell.y) s.mining = { x: cell.x, y: cell.y, prog: 0, count: s.mining?.count ?? 0 };
  return null;
}

function tickMining(s: GameState) {
  const m = s.mining;
  if (!m) return;
  const it = oreAt(s, m.x, m.y);
  if (!it || !inReach(s, m.x, m.y)) { s.mining = null; return; }
  m.prog++;
  if (m.prog >= mineTicks(s)) {
    m.prog = 0;
    takeOre(s, m.x, m.y);
    m.count++;
    s.minedTotal++;
    s.store[it] = (s.store[it] ?? 0) + 1;
    s.lastActionMs = s.playMs;
    if (s.minedTotal % 10 === 1) logEvent(s, 'mine', { item: it, total: s.minedTotal });
  }
}

export const HAND_RECIPES = ['plat', 'trad'] as const;
export type HandRecipe = (typeof HAND_RECIPES)[number];

/** Handförädling: gör plåt eller tråd av malm i ryggsäcken, långsamt (samma tid som maskinen).
 * Räknas inte till beställningarna – den finns så att man aldrig fastnar utan byggmaterial. */
export function queueCraft(s: GameState, recipe: HandRecipe, n = 5): string | null {
  const r = RECIPES[recipe];
  const [raw, need] = Object.entries(r.inputs)[0] as [Item, number];
  s.craft ??= {};
  const have = Math.floor((s.store[raw] ?? 0) / need) - (s.craft[recipe] ?? 0);
  if (have < 1) return `Ryggsäcken har för lite ${ITEM_INFO[raw].name.toLowerCase()}. Bryt malm först.`;
  s.craft[recipe] = (s.craft[recipe] ?? 0) + Math.min(n, have);
  return null;
}

function tickCraft(s: GameState) {
  const rec = HAND_RECIPES.find((k) => (s.craft?.[k] ?? 0) > 0);
  if (!rec || !s.craft) { s.craftProg = 0; return; }
  const r = RECIPES[rec];
  const [raw, need] = Object.entries(r.inputs)[0] as [Item, number];
  if ((s.store[raw] ?? 0) < need) { delete s.craft[rec]; s.craftProg = 0; return; }
  s.craftProg = (s.craftProg ?? 0) + 1;
  if (s.craftProg >= Math.max(1, Math.floor((r.seconds * TPS) / fx(s, 'hand', 1)))) {
    s.craftProg = 0;
    s.store[raw] = (s.store[raw] ?? 0) - need;
    s.store[r.output] = (s.store[r.output] ?? 0) + r.count;
    s.craft[rec] = (s.craft[rec] ?? 0) - 1;
    if ((s.craft[rec] ?? 0) <= 0) delete s.craft[rec];
  }
}

/** Lägg malm ur ryggsäcken i en lucka på bänken (bänkfasen). */
export function loadHatch(s: GameState, x: number, y: number): boolean {
  if (s.phase !== 'bench') return false;
  const e = entityAt(s.bench.grid, x, y);
  if (!e || e.kind !== 'source' || e.role !== 'hatch') return false;
  const n = Math.min(Math.floor(s.store[e.item] ?? 0), e.cap - Math.floor(e.stock));
  if (n > 0) {
    s.store[e.item] = (s.store[e.item] ?? 0) - n;
    e.stock += n;
    logEvent(s, 'load', { item: e.item, n });
  }
  return true;
}

// ---------- leveranser och beställningar ----------

function onDeliver(s: GameState, sink: SinkE, item: Item) {
  if (sink.role !== 'store') return;
  s.store[item] = (s.store[item] ?? 0) + 1;
  const o = ORDERS[s.orderIdx];
  if (o && o.kind === 'count' && o.item === item) s.orderCount++;
  const so = currentSideOrder(s);
  if (so && so.kind === 'count' && so.item === item) s.sideCount = (s.sideCount ?? 0) + 1;
  if (s.phase === 'floor') s.flowCur[item] = (s.flowCur[item] ?? 0) + 1;
}

export function flowRate(s: GameState, item: Item) {
  return (s.flowBuckets[item] ?? []).reduce((a, b) => a + b, 0);
}

function completeOrder(s: GameState) {
  const o = ORDERS[s.orderIdx];
  for (const u of o.unlocks) if (!s.unlocks.includes(u)) s.unlocks.push(u);
  s.store = addCost(s.store, o.reward);
  logEvent(s, 'order_done', { order: o.id });
  s.orderIdx++;
  s.orderCount = 0;
  s.flowHold = 0;
  const next = ORDERS[s.orderIdx];
  if (o.unlocks.includes('floor')) {
    say(s, 'Bänken räcker inte. Gå in i den (E) och tryck Försegla – det du byggt blir en container du kan ställa ut i världen.');
  } else if (next) {
    say(s, `Klart: ${o.text}. ${next.flavor}`);
  }
  if (!next) {
    logEvent(s, 'goal_reached');
    say(s, 'Norrsken Rymdteknik har fått sina sondmoduler. Hallen bakom golvet är nästa version. Spela vidare om du vill – rekorden räknas.');
  }
}

/** Bergslagets beställning just nu, eller null om kolet inte är hittat eller stegen är klar. */
export function currentSideOrder(s: GameState) {
  if (!hasUnlock(s, 'kol')) return null;
  return SIDE_ORDERS[s.sideIdx ?? 0] ?? null;
}

function completeSideOrder(s: GameState) {
  const o = SIDE_ORDERS[s.sideIdx ?? 0];
  for (const u of o.unlocks) if (!s.unlocks.includes(u)) s.unlocks.push(u);
  s.store = addCost(s.store, o.reward);
  logEvent(s, 'order_done', { order: `B${o.id}` });
  s.sideIdx = (s.sideIdx ?? 0) + 1;
  s.sideCount = 0;
  s.sideHold = 0;
  const next = currentSideOrder(s);
  if (next) say(s, `Bergslaget: klart, ${o.text.toLowerCase()}. ${next.flavor}`);
  else say(s, 'Bergslaget är nöjda. Ritningen Tråd av folie är din: pressen gör folie av koppar, och dragverket drar 3 tråd av varje folie.');
}

function tickSideOrders(s: GameState) {
  // upptäckt: första kolet i ryggsäcken öppnar kolgrenen
  if (!hasUnlock(s, 'kol') && (s.store.kol ?? 0) > 0) {
    s.unlocks.push('kol', 'smaltverk');
    logEvent(s, 'discover', { item: 'kol' });
    say(s, 'Du har hittat kol. Smältverket gör stål av 2 metall + 1 kol, dragverket drar kolfiber och ugnen bränner grafit. Bergslaget vill köpa stål.');
  }
  const o = currentSideOrder(s);
  if (!o) return;
  if (o.kind === 'count') {
    if ((s.sideCount ?? 0) >= o.amount) completeSideOrder(s);
    return;
  }
  if (s.phase !== 'floor') return;
  if (flowRate(s, o.item) >= o.amount) s.sideHold = (s.sideHold ?? 0) + 1;
  else s.sideHold = 0;
  if ((s.sideHold ?? 0) >= (o.minutes ?? 1) * TICKS_PER_MIN) completeSideOrder(s);
}

/** Ritningar som inte är upplåsta: formarna byter inte till dem. */
export function syncLocks(s: GameState) {
  tuning.beltStep = fx(s, 'beltStep', BELT_STEP);
  tuning.drillTicks = TICKS_PER_MIN / fx(s, 'drillRate', DRILL_RATE);
  verbLocks.locked = new Set(GATED_VERBS.filter((r) => !hasUnlock(s, `recipe:${r}`)));
}

function tickOrders(s: GameState) {
  tickSideOrders(s);
  const o = ORDERS[s.orderIdx];
  if (!o) return;
  if (o.kind === 'count') {
    if (s.orderCount >= o.amount) completeOrder(s);
    return;
  }
  if (s.phase !== 'floor') return;
  if (flowRate(s, o.item) >= o.amount) s.flowHold++;
  else s.flowHold = 0;
  if (s.flowHold >= (o.minutes ?? 1) * TICKS_PER_MIN) completeOrder(s);
}

function rollBuckets(s: GameState) {
  for (const it of new Set([...Object.keys(s.flowBuckets), ...Object.keys(s.flowCur)]) as Set<Item>) {
    const b = (s.flowBuckets[it] ??= []);
    b.push(s.flowCur[it] ?? 0);
    if (b.length > 60) b.shift();
  }
  s.flowCur = {};
}

export function floorArea(s: GameState) {
  return s.floor.entities
    .filter((e) => e.kind !== 'source' && e.kind !== 'sink' && e.kind !== 'workbench')
    .reduce((a, e) => a + e.w * e.h, 0);
}

export function floorCost(s: GameState) {
  let c: Cost = {};
  for (const e of s.floor.entities) {
    if (e.kind === 'instance') c = addCost(c, getVersion(s, e.moduleId, e.version)?.card.cost ?? {});
    else c = addCost(c, entityCost(e));
  }
  return Object.values(c).reduce((a, b) => a + (b ?? 0), 0);
}

function tickRecords(s: GameState) {
  if (s.orderIdx < ORDERS.length) return;
  const rate = flowRate(s, 'sondmodul');
  const r = s.records;
  if (rate > r.bestRate) { r.bestRate = rate; logEvent(s, 'record', { kind: 'bestRate', value: rate }); }
  if (rate >= 6) {
    const area = floorArea(s);
    const cost = floorCost(s);
    if (r.minArea === null || area < r.minArea) { r.minArea = area; logEvent(s, 'record', { kind: 'minArea', value: area }); }
    if (r.minCost === null || cost < r.minCost) { r.minCost = cost; logEvent(s, 'record', { kind: 'minCost', value: cost }); }
  }
}

// ---------- uppgraderingsvågen ----------

function canPay(s: GameState, c: Cost) {
  return (Object.entries(c) as [Item, number][]).every(([it, n]) => n <= 0 || (s.store[it] ?? 0) >= n);
}
function pay(s: GameState, c: Cost) {
  for (const [it, n] of Object.entries(c) as [Item, number][]) s.store[it] = (s.store[it] ?? 0) - n;
}
const refund = (s: GameState, c: Cost) => { s.store = addCost(s.store, c); };

function footprintFits(s: GameState, inst: InstanceE, version: number) {
  const v = getVersion(s, inst.moduleId, version)!;
  const b = boxSize(v.frame);
  const sz = rotatedSize(b.w, b.h, inst.rot);
  if (!inWorld(inst.x, inst.y, sz.w, sz.h)) return null;
  if (!isFree(s.floor, inst.x, inst.y, sz.w, sz.h, inst.id)) return null;
  return sz;
}

function tickWave(s: GameState) {
  const inst = s.floor.entities.find((e): e is InstanceE => e.kind === 'instance' && e.pendingVersion !== null);
  if (!inst) return;
  const target = inst.pendingVersion!;
  const sz = footprintFits(s, inst, target);
  if (!sz) { inst.pendingVersion = null; inst.stale = true; return; }
  const diff = costDiff(getVersion(s, inst.moduleId, target)!.card.cost, getVersion(s, inst.moduleId, inst.version)!.card.cost);
  if (!canPay(s, diff)) { inst.flow.reason = 'väntar på material'; return; }
  pay(s, diff);
  inst.version = target;
  inst.w = sz.w; inst.h = sz.h;
  inst.pendingVersion = null;
  inst.stale = false;
  inst.flash = 40;
  inst.flow = emptyFlow();
  touch(s.floor);
  logEvent(s, 'upgrade', { module: inst.moduleId, version: target });
}

// ---------- tick ----------

export function tick(s: GameState) {
  s.tick++;
  syncLocks(s);
  const ctx = ctxFor(s);
  tickGrid(s.bench.grid, ctx);
  if (s.phase === 'floor') {
    tickGrid(s.floor, ctx);
    if (s.tick % 10 === 0) tickWave(s);
  } else {
    tickGrid(s.floor, ctx); // borrar och band i världen matar bänken redan i bänkfasen
  }
  tickMining(s);
  tickCraft(s);
  if (s.tick % 10 === 0) tickResearch(s);
  if (s.tick % 20 === 0) {
    rollBuckets(s);
    recordBenchHist(s);
    tickRecords(s);
  }
  tickOrders(s);
}

function recordBenchHist(s: GameState) {
  const counts: Record<string, number> = {};
  for (const e of s.bench.grid.entities) {
    if (e.kind === 'source' && e.portId) counts[`${e.portId}|${e.item}`] = e.emitted;
    if (e.kind === 'sink' && e.portId) for (const [it, n] of Object.entries(e.counts)) counts[`${e.portId}|${it}`] = n!;
  }
  s.benchHist.push({ tick: s.tick, counts });
  if (s.benchHist.length > 31) s.benchHist.shift();
}

/** Takt per port på bänken de senaste 30 sekunderna, per minut. */
export function benchRates(s: GameState): Record<string, number> {
  const h = s.benchHist;
  if (h.length < 2) return {};
  const a = h[0], b = h[h.length - 1];
  const mins = (b.tick - a.tick) / TICKS_PER_MIN;
  const r: Record<string, number> = {};
  for (const [k, n] of Object.entries(b.counts)) r[k] = (n - (a.counts[k] ?? 0)) / mins;
  return r;
}

// ---------- bygga och riva ----------

export function toolUnlocked(s: GameState, t: Tool): boolean {
  switch (t.kind) {
    case 'belt': return hasUnlock(s, 'belt');
    case 'splitter': return hasUnlock(s, 'splitter');
    case 'bridge': return hasUnlock(s, 'bridge');
    case 'drill': return hasUnlock(s, 'drill');
    case 'sorter': return hasUnlock(s, 'sorter');
    case 'machine':
      if (t.mtype === 'ugn') return hasUnlock(s, 'ugn');
      if (t.mtype === 'smaltverk') return hasUnlock(s, 'smaltverk');
      if (t.mtype === 'montering') return hasUnlock(s, 'montering');
      return true;
    case 'inport': case 'outport': return s.phase === 'floor';
    case 'copy': return s.phase === 'floor';
    case 'select': case 'remove': return true;
    default: return true;
  }
}

/** Bygget kostar på riktigt under bänkfasen och på golvet. Ritbordet är gratis. */
const paysOn = (s: GameState, view: View) => view === 'floor' || s.phase === 'bench';

export function inBounds(s: GameState, view: View, x: number, y: number, w: number, h: number) {
  if (view !== 'bench') return inWorld(x, y, w, h);
  return x >= 0 && y >= 0 && x + w <= s.bench.frame.w && y + h <= s.bench.frame.h;
}

export function costLabel(c: Cost) {
  return (Object.entries(c) as [Item, number][]).filter(([, n]) => n).map(([it, n]) => `${n} ${ITEM_INFO[it].name.toLowerCase()}`).join(', ');
}

export function build(s: GameState, view: View, tool: Tool, x: number, y: number, rot: Dir): string | null {
  if (!toolUnlocked(s, tool)) return 'Inte upplåst ännu.';
  if (tool.kind === 'copy') return placeCopy(s, tool.moduleId, x, y, rot);
  const grid = view === 'bench' ? s.bench.grid : s.floor;
  let e: Omit<Entity, 'id'>;
  switch (tool.kind) {
    case 'belt': e = makeBelt(x, y, rot); break;
    case 'drill': {
      if (view !== 'floor') return 'Borren ställs i världen, på malm.';
      const counts = new Map<Item, number>();
      for (let dx = 0; dx < 2; dx++) for (let dy = 0; dy < 2; dy++) {
        const it = oreAt(s, x + dx, y + dy);
        if (it) counts.set(it, (counts.get(it) ?? 0) + 1);
      }
      const best = [...counts.entries()].sort((a, b) => b[1] - a[1])[0];
      if (!best) return 'Borren måste stå på malm.';
      e = makeDrill(x, y, rot, best[0]);
      break;
    }
    case 'splitter': e = makeSplitter(x, y, rot); break;
    case 'bridge': e = makeBridge(x, y); break;
    case 'sorter': e = makeSorter(x, y, rot, tool.filter); break;
    case 'machine': {
      if (view === 'floor') return 'Maskiner byggs inne i arbetsbänken (E). I världen finns borrar, band och containrar.';
      const def = MACHINES[tool.mtype];
      let recipe = tool.recipe ?? def.fixedRecipe ?? null;
      if (recipe && !def.fixedRecipe && !hasUnlock(s, `recipe:${recipe}`)) recipe = null;
      e = makeMachine(tool.mtype, x, y, rot, recipe);
      break;
    }
    default: return null;
  }
  if (!inBounds(s, view, e.x, e.y, e.w, e.h)) return view === 'bench' ? 'Utanför ramen.' : 'Utanför världen.';
  // Bandbron läggs ovanpå ett befintligt band: bandet ersätts och varan följer med.
  const under = tool.kind === 'bridge' ? entityAt(grid, x, y) : undefined;
  if (under && under.kind !== 'belt') return 'Bandbron läggs på ett band eller en tom ruta.';
  if (!under && !isFree(grid, e.x, e.y, e.w, e.h)) return 'Upptaget.';
  if (view === 'floor') {
    if (!inReach(s, e.x, e.y, e.w, e.h)) return 'För långt bort – gå närmare.';
    if (SOLID.has(e.kind) && coversPlayer(s, e.x, e.y, e.w, e.h)) return 'Gubben står i vägen.';
  }
  const cost = entityCost(e as Entity);
  if (paysOn(s, view)) {
    if (!canPay(s, cost)) return `Förrådet räcker inte (${costLabel(cost)}).`;
    pay(s, cost);
  }
  if (under && under.kind === 'belt') {
    if (paysOn(s, view)) refund(s, entityCost(under));
    if (under.item) (e as BridgeE).lanes[under.rot % 2] = { item: under.item, dir: under.rot, prog: under.prog };
    removeEntity(grid, under.id);
  }
  addEntity(grid, e as never);
  const full = e as Entity;
  logEvent(s, 'build', { view, kind: full.kind, mtype: full.kind === 'machine' ? full.mtype : undefined });
  return null;
}

/** Lägg ett band och vrid föregående band mot det (för dragning). */
export function setRot(s: GameState, view: View, x: number, y: number, rot: Dir) {
  const grid = view === 'bench' ? s.bench.grid : s.floor;
  const e = entityAt(grid, x, y);
  if (e && (e.kind === 'belt' || e.kind === 'splitter' || e.kind === 'sorter') && e.rot !== rot) {
    e.rot = rot;
    touch(grid);
  }
}

export function remove(s: GameState, view: View, x: number, y: number): string | null {
  const grid = view === 'bench' ? s.bench.grid : s.floor;
  const e = entityAt(grid, x, y);
  if (!e) return null;
  if (view === 'floor' && !inReach(s, e.x, e.y, e.w, e.h)) return 'För långt bort – gå närmare.';
  if (e.kind === 'workbench') return 'Arbetsbänken står kvar.';
  if (e.kind === 'source' || e.kind === 'sink') {
    if (view === 'bench' && e.portId && s.phase === 'floor') return removePort(s, e.portId);
    return 'Den går inte att riva.';
  }
  if (e.kind === 'instance') {
    refund(s, getVersion(s, e.moduleId, e.version)?.card.cost ?? {});
    removeEntity(grid, e.id);
    logEvent(s, 'copy_removed', { module: e.moduleId, version: e.version });
    return null;
  }
  if (paysOn(s, view)) refund(s, entityCost(e));
  removeEntity(grid, e.id);
  logEvent(s, 'remove', { view, kind: e.kind });
  return null;
}

export function setRecipe(s: GameState, id: number, recipe: RecipeId) {
  const e = s.bench.grid.entities.find((x) => x.id === id);
  if (!e || e.kind !== 'machine' || MACHINES[e.mtype].fixedRecipe) return;
  if (!hasUnlock(s, `recipe:${recipe}`)) return;
  e.recipe = recipe; e.inBuf = {}; e.prog = -1; e.out = 0;
  logEvent(s, 'recipe', { recipe });
}

export function setSorterFilter(s: GameState, view: View, id: number, item: Item) {
  const grid = view === 'bench' ? s.bench.grid : s.floor;
  const e = grid.entities.find((x) => x.id === id);
  if (e && e.kind === 'sorter') e.filter = item;
}

// ---------- ram och portar (ritbordet) ----------

export function portAtCell(s: GameState, x: number, y: number): { edge: Dir; offset: number } | null {
  const { w, h } = s.bench.frame;
  if (x === -1 && y >= 0 && y < h) return { edge: 3, offset: y };
  if (x === w && y >= 0 && y < h) return { edge: 1, offset: y };
  if (y === -1 && x >= 0 && x < w) return { edge: 0, offset: x };
  if (y === h && x >= 0 && x < w) return { edge: 2, offset: x };
  return null;
}

export function placePort(s: GameState, x: number, y: number, dir: 'in' | 'out', item: Item | null): string | null {
  if (s.phase !== 'floor') return 'Portar kan flyttas först när golvet är öppet.';
  const at = portAtCell(s, x, y);
  if (!at) return 'Portar placeras på ramens kant, utanför rutnätet.';
  s.bench.ports = s.bench.ports.filter((p) => !(p.edge === at.edge && p.offset === at.offset));
  s.bench.ports.push({ ...at, dir, item: dir === 'in' ? item : null });
  syncBenchPorts(s);
  logEvent(s, 'port', { act: 'place', dir, item });
  return null;
}

export function removePort(s: GameState, id: string): string | null {
  s.bench.ports = s.bench.ports.filter((p) => portId(p) !== id);
  syncBenchPorts(s);
  logEvent(s, 'port', { act: 'remove' });
  return null;
}

export function setFrame(s: GameState, w: number, h: number): string | null {
  if (s.phase !== 'floor') return 'Ramen kan ändras först när golvet är öppet.';
  w = Math.max(2, Math.min(maxFrame(s).w, w));
  h = Math.max(2, Math.min(maxFrame(s).h, h));
  for (const e of s.bench.grid.entities) {
    if (e.kind === 'source' || e.kind === 'sink') continue;
    if (e.x + e.w > w || e.y + e.h > h) return 'Något står utanför den nya ramen. Flytta det först.';
  }
  s.bench.frame = { w, h };
  s.bench.ports = s.bench.ports.filter((p) => p.offset < edgeLength(p.edge, s.bench.frame));
  syncBenchPorts(s);
  logEvent(s, 'frame', { w, h });
  return null;
}

// ---------- försegling ----------

export interface SealResult { error?: string; moduleId?: string; preview?: ResealPreview; removedPorts?: string[] }

export interface ResealPreview {
  moduleId: string;
  next: ModuleVersion;
  prev: ModuleVersion;
  copies: number;
  costPerCopy: Cost;
  rates: { item: Item; before: number; after: number }[];
  portChanges: string[];
  newPorts: number;
  blocked: number;
  removedPorts: string[];
}

function rateByItem(v: ModuleVersion, side: 'outputs' | 'inputs') {
  const r: Partial<Record<Item, number>> = {};
  for (const f of v.card[side]) r[f.item] = (r[f.item] ?? 0) + f.rate;
  return r;
}

function prepareVersion(s: GameState): { v?: ModuleVersion; error?: string; removed: string[] } {
  const b = s.bench;
  const coll = portCollisions(b.ports);
  if (coll.length) return { error: 'Två portar hamnar på samma ruta på lådan. Flytta isär dem (minst två rutor).', removed: [] };
  syncLocks(s);
  const m = measure(b.frame, b.grid.entities, b.ports);
  if (!m.card.outputs.length) return { error: 'Modulen producerar ingenting i provkörningen. Den behöver en utport som får varor.', removed: [] };
  const ports = b.ports.filter((p) => !m.unusedPorts.includes(portId(p)));
  const v: ModuleVersion = {
    frame: { ...b.frame },
    entities: cleanCopy(b.grid.entities),
    ports: ports.map((p) => ({ ...p })),
    card: m.card,
  };
  return { v, removed: m.unusedPorts };
}

export function seal(s: GameState, name?: string): SealResult {
  if (s.phase === 'bench' && !hasUnlock(s, 'floor')) return { error: 'Leverera 20 motorer först.' };
  const p = prepareVersion(s);
  if (!p.v) return { error: p.error };
  const b = s.bench;
  if (b.editing) {
    const def = getModule(s, b.editing)!;
    const prev = def.versions[def.versions.length - 1];
    const before = rateByItem(prev, 'outputs');
    const after = rateByItem(p.v, 'outputs');
    const items = new Set([...Object.keys(before), ...Object.keys(after)]) as Set<Item>;
    const newPorts = boxPorts(p.v.frame, p.v.ports, 0);
    const portChanges = boxPorts(prev.frame, prev.ports, 0)
      .filter((q) => !newPorts.some((n) => n.cx === q.cx && n.cy === q.cy && n.outward === q.outward && n.dir === q.dir))
      .map((q) => q.id);
    const oldPorts = boxPorts(prev.frame, prev.ports, 0);
    const newPortCount = newPorts.filter((n) => !oldPorts.some((q) => q.cx === n.cx && q.cy === n.cy && q.outward === n.outward && q.dir === n.dir)).length;
    const copies = s.floor.entities.filter((e): e is InstanceE => e.kind === 'instance' && e.moduleId === def.id);
    // vilka kopior får inte plats om lådan växer?
    const tmpDef: ModuleDef = { ...def, versions: [...def.versions, p.v] };
    const tmpState = { ...s, library: s.library.map((m) => (m.id === def.id ? tmpDef : m)) };
    const blocked = copies.filter((c) => !footprintFits(tmpState, c, tmpDef.versions.length)).length;
    return {
      preview: {
        moduleId: def.id, next: p.v, prev, copies: copies.length,
        costPerCopy: costDiff(p.v.card.cost, prev.card.cost),
        rates: [...items].map((it) => ({ item: it, before: before[it] ?? 0, after: after[it] ?? 0 })),
        portChanges, newPorts: newPortCount, blocked, removedPorts: p.removed,
      },
    };
  }
  const id = `m${s.nextModuleId++}`;
  const def: ModuleDef = { id, name: name || defaultName(p.v), versions: [p.v] };
  s.library.push(def);
  const first = s.phase === 'bench';
  logEvent(s, 'seal', { module: id, first, rates: p.v.card.outputs, box: p.v.card.box, cost: p.v.card.cost });
  if (first) {
    s.phase = 'floor';
    s.freeCopies = 1;
    say(s, 'Det du byggt var hela tiden en maskin. Ställ ut containern i världen och mata den med band från borrarna. Bänken är nu ditt ritbord (Tab).');
    say(s, ORDERS[s.orderIdx]?.flavor ?? '');
  }
  if (first) {
    // Bänkens maskiner har flyttat in i lådan. Ritbordet börjar tomt.
    clearBench(s);
    b.frame = { w: BENCH_W, h: BENCH_H };
    b.ports = DEFAULT_PORTS.map((q) => ({ ...q }));
    b.editing = null;
    b.name = '';
    syncBenchPorts(s);
  } else {
    b.editing = id;
    b.name = def.name;
  }
  return { moduleId: id, removedPorts: p.removed };
}

function defaultName(v: ModuleVersion) {
  const out = v.card.outputs[0]?.item;
  const names: Partial<Record<Item, string>> = {
    plat: 'Plåtlinje', trad: 'Trådlinje', wafer: 'Waferlinje', motor: 'Motorlinje', ram: 'Ramlinje',
    kretskort: 'Kretskortslinje', sensor: 'Sensorlinje', servo: 'Servolinje', sondmodul: 'Sondlinje',
  };
  return (out && names[out]) || 'Modul';
}

export function applyReseal(s: GameState, pv: ResealPreview, choice: 'update' | 'fork'): string {
  const def = getModule(s, pv.moduleId)!;
  if (choice === 'fork') {
    const id = `m${s.nextModuleId++}`;
    s.library.push({ id, name: `${def.name} B`, versions: [pv.next] });
    s.bench.editing = id;
    s.bench.name = `${def.name} B`;
    logEvent(s, 'reseal', { module: def.id, choice, newModule: id, copies: pv.copies });
    return id;
  }
  def.versions.push(pv.next);
  const n = def.versions.length;
  for (const e of s.floor.entities) {
    if (e.kind !== 'instance' || e.moduleId !== def.id) continue;
    if (footprintFits(s, e, n)) { e.pendingVersion = n; e.stale = false; } else { e.stale = true; e.pendingVersion = null; }
  }
  logEvent(s, 'reseal', { module: def.id, choice, version: n, copies: pv.copies, rates: pv.next.card.outputs, blocked: pv.blocked });
  return def.id;
}

export function logResealCancel(s: GameState, pv: ResealPreview) {
  logEvent(s, 'reseal', { module: pv.moduleId, choice: 'cancel', copies: pv.copies });
}

export function retryUpgrade(s: GameState, instId: number) {
  const e = s.floor.entities.find((x) => x.id === instId);
  if (!e || e.kind !== 'instance') return;
  const def = getModule(s, e.moduleId)!;
  if (e.version < def.versions.length) { e.pendingVersion = def.versions.length; e.stale = false; }
}

// ---------- kopior ----------

export function placeCopy(s: GameState, moduleId: string, x: number, y: number, rot: Dir): string | null {
  const def = getModule(s, moduleId);
  if (!def) return 'Okänd modul.';
  const n = def.versions.length;
  const v = def.versions[n - 1];
  const e = makeInstance(moduleId, n, x, y, rot, v.frame);
  if (!inBounds(s, 'floor', e.x, e.y, e.w, e.h)) return 'Utanför golvet.';
  if (!isFree(s.floor, e.x, e.y, e.w, e.h)) return 'Upptaget.';
  if (!inReach(s, e.x, e.y, e.w, e.h)) return 'För långt bort – gå närmare.';
  if (coversPlayer(s, e.x, e.y, e.w, e.h)) return 'Gubben står i vägen.';
  const free = s.freeCopies > 0;
  if (!free) {
    if (!canPay(s, v.card.cost)) return `Förrådet räcker inte (${costLabel(v.card.cost)}).`;
    pay(s, v.card.cost);
  } else s.freeCopies--;
  addEntity(s.floor, e as never);
  logEvent(s, 'copy_placed', { module: moduleId, version: n, free });
  return null;
}

// ---------- ritbordet ----------

function clearBench(s: GameState) {
  const g = s.bench.grid;
  for (const e of g.entities.slice()) if (e.kind !== 'source' && e.kind !== 'sink') removeEntity(g, e.id);
}

export function newDesign(s: GameState) {
  clearBench(s);
  s.bench.frame = { w: BENCH_W, h: BENCH_H };
  s.bench.ports = DEFAULT_PORTS.map((p) => ({ ...p }));
  s.bench.editing = null;
  s.bench.name = '';
  syncBenchPorts(s);
  logEvent(s, 'new_design');
}

export function openModule(s: GameState, moduleId: string) {
  const def = getModule(s, moduleId);
  if (!def) return;
  const v = def.versions[def.versions.length - 1];
  clearBench(s);
  s.bench.frame = { ...v.frame };
  s.bench.ports = v.ports.map((p) => ({ ...p }));
  for (const e of cleanCopy(v.entities)) {
    const { id: _id, ...rest } = e;
    void _id;
    addEntity(s.bench.grid, rest as never);
  }
  s.bench.editing = moduleId;
  s.bench.name = def.name;
  syncBenchPorts(s);
  logEvent(s, 'open_module', { module: moduleId, version: def.versions.length });
}

export function renameModule(s: GameState, id: string, name: string) {
  const d = getModule(s, id);
  if (d && name.trim()) { d.name = name.trim(); s.bench.name = d.name; }
}

export function benchHasContent(s: GameState) {
  return s.bench.grid.entities.some((e) => e.kind !== 'source' && e.kind !== 'sink');
}

// ---------- sparning ----------

export function serialize(s: GameState) {
  return JSON.stringify(s);
}

export function deserialize(json: string): GameState | null {
  try {
    const s = JSON.parse(json) as GameState;
    if (s.saveVersion !== 2) return null; // v0.1-sparningar startar om
    s.mining = null;
    s.ore = generateOre(); // malmkartan räknas alltid fram, så att nya fält syns i gamla sparningar
    s.craft = {};
    s.records ??= { bestRate: 0, minArea: null, minCost: null };
    s.messages ??= [];
    cellIndex(s.bench.grid);
    return s;
  } catch {
    return null;
  }
}

// ---------- export av mätlogg ----------

export function exportLog(s: GameState) {
  const ev = s.log;
  const find = (t: string) => ev.find((e) => e.type === t);
  const goal = find('goal_reached');
  const after = goal ? ev.filter((e) => e.ms > goal.ms && ACTIONS.has(e.type)) : [];
  const activeMinutesAfterGoal = new Set(after.map((e) => Math.floor(e.ms / 60000))).size;
  const reseals = ev.filter((e) => e.type === 'reseal');
  return {
    exportedAt: new Date().toISOString(),
    prototype: 'skala-v0.1',
    summary: {
      playMinutes: Math.round(s.playMs / 600) / 100,
      ordersDone: s.orderIdx,
      firstSealMin: find('seal') ? Math.round(find('seal')!.ms / 600) / 100 : null,
      seals: ev.filter((e) => e.type === 'seal').length,
      reseals: {
        update: reseals.filter((e) => e.data?.choice === 'update').length,
        fork: reseals.filter((e) => e.data?.choice === 'fork').length,
        cancel: reseals.filter((e) => e.data?.choice === 'cancel').length,
      },
      upgradesApplied: ev.filter((e) => e.type === 'upgrade').length,
      copiesPlaced: ev.filter((e) => e.type === 'copy_placed').length,
      copiesRemoved: ev.filter((e) => e.type === 'copy_removed').length,
      insynOpened: ev.filter((e) => e.type === 'insyn').length,
      goalReachedMin: goal ? Math.round(goal.ms / 600) / 100 : null,
      actionsAfterGoal: after.length,
      activeMinutesAfterGoal,
      recordImprovementsAfterGoal: ev.filter((e) => e.type === 'record').length,
      idlePeriods: ev.filter((e) => e.type === 'idle').length,
      records: s.records,
      library: s.library.map((m) => ({ id: m.id, name: m.name, versions: m.versions.length })),
    },
    events: ev,
  };
}
