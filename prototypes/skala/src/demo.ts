// Demolägen för skärmbilder och snabb genomgång: ?demo=start | bryt | bank | golv | insyn | forsegla
// Demolägen sparar aldrig, så ett riktigt sparat spel påverkas inte.
import { ORE_PATCHES, type Item } from './sim/balance';
import {
  build, newGame, openModule, oreAt, placeCopy, placePort, seal, tick, type GameState, type ResealPreview, type Tool, type View,
} from './sim/game';
import type { Dir } from './sim/types';

const belt: Tool = { kind: 'belt' };
const N: Dir = 0, E: Dir = 1, S: Dir = 2;

function near(s: GameState, x: number, y: number) { s.player.x = x + 0.5; s.player.y = y + 2.5; }

function lay(s: GameState, view: View, cells: [number, number, Dir][]) {
  for (const [x, y, d] of cells) {
    if (view === 'floor') near(s, x, y);
    build(s, view, belt, x, y, d);
  }
}

/** Motorlinjen i övre halvan av bänken (samma som i testerna). */
function motorLineTop(s: GameState) {
  for (const e of s.bench.grid.entities.slice()) {
    if (e.kind !== 'source' && e.kind !== 'sink') s.bench.grid.entities.splice(s.bench.grid.entities.indexOf(e), 1);
  }
  s.bench.grid.rev++;
  lay(s, 'bench', [[0, 1, E], [2, 1, E], [3, 1, E], [0, 3, E], [2, 3, E], [3, 3, N], [3, 2, E]]);
  build(s, 'bench', { kind: 'machine', mtype: 'press' }, 1, 1, E);
  build(s, 'bench', { kind: 'machine', mtype: 'dragverk' }, 1, 3, E);
  build(s, 'bench', { kind: 'machine', mtype: 'montering', recipe: 'motor' }, 4, 1, E);
  lay(s, 'bench', [[6, 1, E], [7, 1, E], [8, 1, E], [9, 1, S], [9, 2, S], [9, 3, E]]);
}

function benchPhase(): GameState {
  const s = newGame();
  s.unlocks.push('drill', 'montering', 'recipe:motor', 'splitter', 'floor', 'bridge');
  s.orderIdx = 2;
  s.store = { plat: 300, trad: 150, metall: 20, koppar: 20 };
  motorLineTop(s);
  for (const e of s.bench.grid.entities) if (e.kind === 'source' && e.role === 'hatch' && e.item !== 'kisel') e.stock = 40;
  return s;
}

/** En 2x2-ruta helt på malm, nära fältets mitt. */
function drillSpot(s: GameState, item: Item, which = 0): { x: number; y: number } {
  const p = ORE_PATCHES.filter((q) => q.item === item)[which];
  let best = { x: Math.round(p.cx), y: Math.round(p.cy) }, bestD = 1e9;
  for (let y = Math.floor(p.cy - p.r); y <= p.cy + p.r; y++) for (let x = Math.floor(p.cx - p.r); x <= p.cx + p.r; x++) {
    if ([0, 1].every((dx) => [0, 1].every((dy) => oreAt(s, x + dx, y + dy) === item))) {
      const d = Math.hypot(x + 1 - p.cx, y + 1 - p.cy);
      if (d < bestD) { bestD = d; best = { x, y }; }
    }
  }
  return best;
}

function floorPhase(): GameState {
  const s = benchPhase();
  s.orderIdx = 3;
  const { moduleId } = seal(s);
  // container vid (31,15): V:1 metall -> (31,15), V:3 koppar -> (31,16), Ö:3 ut -> (35,16)
  near(s, 32, 10); // gubben ovanför, inte i vägen
  placeCopy(s, moduleId!, 31, 15, 0);
  // metall: borr i metallfältet, ut söderut, ner till rad 15 och österut
  const m = drillSpot(s, 'metall');
  near(s, m.x, m.y);
  build(s, 'floor', { kind: 'drill' }, m.x, m.y, S);
  const mc: [number, number, Dir][] = [];
  for (let y = m.y + 2; y < 15; y++) mc.push([m.x, y, S]);
  mc.push([m.x, 15, E]);
  for (let x = m.x + 1; x <= 30; x++) mc.push([x, 15, E]);
  lay(s, 'floor', mc);
  // koppar: borr i kopparfältet, ut norrut, upp till rad 16 och österut
  const k = drillSpot(s, 'koppar');
  near(s, k.x, k.y - 3);
  build(s, 'floor', { kind: 'drill' }, k.x, k.y, N);
  const kc: [number, number, Dir][] = [];
  for (let y = k.y - 1; y > 16; y--) kc.push([k.x, y, N]);
  kc.push([k.x, 16, E]);
  for (let x = k.x + 1; x <= 30; x++) kc.push([x, 16, E]);
  lay(s, 'floor', kc);
  // ut till lastkajen
  const out: [number, number, Dir][] = [];
  for (let x = 36; x <= 51; x++) out.push([x, 16, E]);
  lay(s, 'floor', out);
  // en andra container som inte är ansluten – den svälter
  near(s, 37, 20);
  placeCopy(s, moduleId!, 31, 21, 0);
  s.player.x = 29.5; s.player.y = 19.5; s.player.facing = -0.6;
  return s;
}

export interface Demo { state: GameState; view: View; zoom?: number; focus?: [number, number]; preview?: ResealPreview }

export function buildDemo(name: string): Demo | null {
  switch (name) {
    case 'start':
      return { state: newGame(), view: 'floor', zoom: 1 };
    case 'bryt': {
      const s = newGame();
      const m = drillSpot(s, 'metall');
      s.player.x = m.x - 1.2; s.player.y = m.y + 0.6; s.player.facing = 0.2;
      s.mining = { x: m.x, y: m.y, prog: 7, count: 0 };
      s.store = { metall: 7 };
      return { state: s, view: 'floor', zoom: 1.6, focus: [m.x, m.y] };
    }
    case 'bank': {
      const s = benchPhase();
      s.player.x = 12.5; s.player.y = 17;
      for (let i = 0; i < 1200; i++) tick(s);
      return { state: s, view: 'bench' };
    }
    case 'golv': {
      const s = floorPhase();
      for (let i = 0; i < 2400; i++) tick(s);
      return { state: s, view: 'floor', zoom: 0.85, focus: [32, 17] };
    }
    case 'insyn': {
      const s = floorPhase();
      for (let i = 0; i < 2400; i++) tick(s);
      return { state: s, view: 'floor', zoom: 2.4, focus: [33.5, 17] };
    }
    case 'forsegla': {
      const s = floorPhase();
      for (let i = 0; i < 1200; i++) tick(s);
      openModule(s, 'm1');
      lay(s, 'bench', [[0, 5, E], [2, 5, E], [3, 5, E], [0, 7, E], [2, 7, E], [3, 7, N], [3, 6, E]]);
      build(s, 'bench', { kind: 'machine', mtype: 'press' }, 1, 5, E);
      build(s, 'bench', { kind: 'machine', mtype: 'dragverk' }, 1, 7, E);
      build(s, 'bench', { kind: 'machine', mtype: 'montering', recipe: 'motor' }, 4, 5, E);
      lay(s, 'bench', [[6, 5, E], [7, 5, E], [8, 5, E], [9, 5, S], [9, 6, E]]);
      placePort(s, -1, 5, 'in', 'metall');
      placePort(s, -1, 7, 'in', 'koppar');
      placePort(s, 10, 6, 'out', null);
      for (let i = 0; i < 600; i++) tick(s);
      const r = seal(s);
      return { state: s, view: 'bench', preview: r.preview };
    }
    default:
      return null;
  }
}
