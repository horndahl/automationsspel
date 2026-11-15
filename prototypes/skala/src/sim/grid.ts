import {
  BELT_STEP, DRILL_RATE, FLOW_BUFFER_SECONDS, MACHINES, RECIPES, TICKS_PER_MIN,
  type Item, type MachineType, type RecipeId,
} from './balance';
import { boxPorts, boxSize, rotatedSize, type BoxPort } from './geometry';
import {
  DX, DY, left, opposite, right,
  type BeltE, type BridgeE, type Dir, type DrillE, type Entity, type WorkbenchE, type FlowState, type Grid, type InstanceE,
  type MachineE, type SimCtx, type SinkE, type SorterE, type SourceE, type SplitterE,
} from './types';

export interface TickCtx extends SimCtx {
  onDeliver?(sink: SinkE, item: Item): void;
  /** Arbetsbänken i världen tar emot varor till bänkens luckor. */
  workbenchAccept?(wb: WorkbenchE, x: number, y: number, item: Item, dir: Dir): boolean;
  /** Borren tar en malm ur fältet under sig. Falskt när fältet är tomt. */
  drillTake?(e: DrillE): boolean;
}

/** Bandens och borrarnas takt. Forskningen ändrar dem; spelet sätter dem före varje tick och mätning. */
export const tuning = { beltStep: BELT_STEP, drillTicks: TICKS_PER_MIN / DRILL_RATE };

// ---------- grundläggande rutnät ----------

export const newGrid = (): Grid => ({ entities: [], nextId: 1, rev: 0 });

const indexCache = new WeakMap<Grid, { rev: number; map: Map<string, Entity> }>();
const key = (x: number, y: number) => `${x},${y}`;

export function cellIndex(grid: Grid): Map<string, Entity> {
  const c = indexCache.get(grid);
  if (c && c.rev === grid.rev) return c.map;
  const map = new Map<string, Entity>();
  for (const e of grid.entities) {
    for (let dx = 0; dx < e.w; dx++) for (let dy = 0; dy < e.h; dy++) map.set(key(e.x + dx, e.y + dy), e);
  }
  indexCache.set(grid, { rev: grid.rev, map });
  return map;
}

export const entityAt = (grid: Grid, x: number, y: number) => cellIndex(grid).get(key(x, y));

export function isFree(grid: Grid, x: number, y: number, w: number, h: number, ignoreId?: number) {
  const idx = cellIndex(grid);
  for (let dx = 0; dx < w; dx++) for (let dy = 0; dy < h; dy++) {
    const e = idx.get(key(x + dx, y + dy));
    if (e && e.id !== ignoreId) return false;
  }
  return true;
}

type NoId<T> = T extends Entity ? Omit<T, 'id'> : never;

export function addEntity<T extends Entity>(grid: Grid, e: NoId<T>): T {
  const full = { ...e, id: grid.nextId++ } as unknown as T;
  grid.entities.push(full);
  grid.rev++;
  return full;
}

export function removeEntity(grid: Grid, id: number) {
  const i = grid.entities.findIndex((e) => e.id === id);
  if (i >= 0) {
    grid.entities.splice(i, 1);
    grid.rev++;
  }
}

export function touch(grid: Grid) {
  grid.rev++;
}

// ---------- konstruktorer ----------

export const makeBelt = (x: number, y: number, rot: Dir): NoId<BeltE> =>
  ({ kind: 'belt', x, y, w: 1, h: 1, rot, item: null, prog: 0 });
export const makeSplitter = (x: number, y: number, rot: Dir): NoId<SplitterE> =>
  ({ kind: 'splitter', x, y, w: 1, h: 1, rot, item: null, ptr: 0 });
export const makeBridge = (x: number, y: number): NoId<BridgeE> =>
  ({ kind: 'bridge', x, y, w: 1, h: 1, rot: 0, lanes: [null, null] });
export const makeSorter = (x: number, y: number, rot: Dir, filter: Item): NoId<SorterE> =>
  ({ kind: 'sorter', x, y, w: 1, h: 1, rot, item: null, filter });

export function makeMachine(mtype: MachineType, x: number, y: number, rot: Dir, recipe?: RecipeId | null): NoId<MachineE> {
  const def = MACHINES[mtype];
  const s = rotatedSize(def.w, def.h, rot);
  return {
    kind: 'machine', mtype, x, y, w: s.w, h: s.h, rot,
    recipe: def.fixedRecipe ?? recipe ?? null,
    inBuf: {}, out: 0, prog: -1, util: 0, status: 'idle', missing: null,
  };
}

export const makeSource = (
  x: number, y: number, rot: Dir, item: Item, role: SourceE['role'], rate: number, cap: number, stock: number, pid?: string,
): NoId<SourceE> => ({ kind: 'source', x, y, w: 1, h: 1, rot, item, role, rate, cap, stock, acc: 0, emitted: 0, portId: pid });

export const makeSink = (x: number, y: number, rot: Dir, role: SinkE['role'], pid?: string): NoId<SinkE> =>
  ({ kind: 'sink', x, y, w: 1, h: 1, rot, role, counts: {}, portId: pid });

export const makeDrill = (x: number, y: number, rot: Dir, item: Item | null): NoId<DrillE> =>
  ({ kind: 'drill', x, y, w: 2, h: 2, rot, item, prog: 0, out: 0, util: 0 });

export const makeWorkbench = (x: number, y: number, w: number, h: number): NoId<WorkbenchE> =>
  ({ kind: 'workbench', x, y, w, h, rot: 0 });

export const emptyFlow = (): FlowState => ({ inBuf: {}, outAcc: {}, util: 0, status: 'starve', reason: 'startar' });

export function makeInstance(moduleId: string, version: number, x: number, y: number, rot: Dir, frame: { w: number; h: number }): NoId<InstanceE> {
  const b = boxSize(frame);
  const s = rotatedSize(b.w, b.h, rot);
  return {
    kind: 'instance', moduleId, version, x, y, w: s.w, h: s.h, rot,
    flow: emptyFlow(), pendingVersion: null, stale: false, flash: 0,
  };
}

// ---------- hjälp ----------

export function machineOutputCell(m: { x: number; y: number; w: number; h: number; rot: Dir }) {
  switch (m.rot) {
    case 0: return { x: m.x, y: m.y - 1 };
    case 1: return { x: m.x + m.w, y: m.y };
    case 2: return { x: m.x, y: m.y + m.h };
    default: return { x: m.x - 1, y: m.y };
  }
}

export function instancePorts(inst: InstanceE, ctx: SimCtx): (BoxPort & { ax: number; ay: number })[] {
  const v = ctx.getVersion(inst.moduleId, inst.version);
  if (!v) return [];
  return boxPorts(v.frame, v.ports, inst.rot).map((p) => ({ ...p, ax: inst.x + p.cx, ay: inst.y + p.cy }));
}

const inCap = (rate: number) => Math.max(3, (rate * FLOW_BUFFER_SECONDS) / 60);
const outCap = (rate: number) => Math.max(2, (rate * FLOW_BUFFER_SECONDS) / 60);

/** `byHand` låter spelaren lägga i en hel handfull på en gång. */
export function machineAccepts(m: MachineE, item: Item, byHand = false): boolean {
  if (!m.recipe) return false;
  const need = RECIPES[m.recipe].inputs[item];
  if (!need) return false;
  return (m.inBuf[item] ?? 0) < (byHand ? Math.max(need * 2, 10) : need * 2);
}

/** Recept som är låsta just nu (ritningar som inte är upplåsta). Sätts av spelet före varje tick och mätning. */
export const verbLocks = { locked: new Set<RecipeId>() };

const machineEmpty = (m: MachineE) => m.prog < 0 && m.out === 0 && Object.values(m.inBuf).every((n) => !n);

/** Formarna är verb: en tom press, ugn eller dragverk ställer om sig efter råvaran som kommer in. */
function switchVerb(m: MachineE, item: Item) {
  const rid = MACHINES[m.mtype].byInput?.[item];
  if (!rid || rid === m.recipe || verbLocks.locked.has(rid) || !machineEmpty(m)) return;
  m.recipe = rid;
  m.inBuf = {};
}

// ---------- överlämning ----------

/** Försök lämna `item` till rutan (x,y). `dir` är riktningen varan rör sig i. */
export function offer(grid: Grid, ctx: TickCtx, x: number, y: number, item: Item, dir: Dir): boolean {
  const e = entityAt(grid, x, y);
  if (!e) return false;
  switch (e.kind) {
    case 'belt':
      if (e.item !== null || dir === opposite(e.rot)) return false;
      e.item = item; e.prog = 0;
      return true;
    case 'bridge': {
      const k = dir % 2;
      if (e.lanes[k]) return false;
      e.lanes[k] = { item, dir, prog: 0 };
      return true;
    }
    case 'splitter':
    case 'sorter':
      if (e.item !== null || dir !== e.rot) return false;
      e.item = item;
      return true;
    case 'machine':
      switchVerb(e, item);
      if (!machineAccepts(e, item)) return false;
      e.inBuf[item] = (e.inBuf[item] ?? 0) + 1;
      return true;
    case 'sink':
      e.counts[item] = (e.counts[item] ?? 0) + 1;
      ctx.onDeliver?.(e, item);
      return true;
    case 'source':
    case 'drill':
      return false;
    case 'workbench':
      return ctx.workbenchAccept?.(e, x, y, item, dir) ?? false;
    case 'instance': {
      const v = ctx.getVersion(e.moduleId, e.version);
      if (!v) return false;
      for (const p of instancePorts(e, ctx)) {
        if (p.dir !== 'in' || p.ax !== x || p.ay !== y || p.outward !== opposite(dir) || p.item !== item) continue;
        const inp = v.card.inputs.find((i) => i.port === p.id);
        if (!inp) return false; // porten används inte
        const buf = e.flow.inBuf[p.id] ?? 0;
        if (buf + 1 > inCap(inp.rate)) return false;
        e.flow.inBuf[p.id] = buf + 1;
        return true;
      }
      return false;
    }
  }
}

// ---------- tick ----------

const UTIL_A = 1 / 600;
/** Utfacket rymmer minst fem varor, så att handfasen inte kräver ett klick varannan sekund. */
export const outCapOf = (count: number) => Math.max(count * 2, 5);

function tickMachine(grid: Grid, ctx: TickCtx, m: MachineE) {
  if (!m.recipe) { m.status = 'idle'; m.util *= 1 - UTIL_A; return; }
  const r = RECIPES[m.recipe];
  const T = r.seconds * 20;
  if (m.prog >= 0) {
    m.prog++;
    if (m.prog >= T) { m.out += r.count; m.prog = -1; }
  }
  if (m.prog < 0) {
    m.missing = null;
    let ok = true;
    for (const [it, n] of Object.entries(r.inputs) as [Item, number][]) {
      if ((m.inBuf[it] ?? 0) < n) { ok = false; m.missing = it; break; }
    }
    if (ok && m.out + r.count <= outCapOf(r.count)) {
      for (const [it, n] of Object.entries(r.inputs) as [Item, number][]) m.inBuf[it] = (m.inBuf[it] ?? 0) - n;
      m.prog = 0;
    }
  }
  if (m.out > 0) {
    const c = machineOutputCell(m);
    if (offer(grid, ctx, c.x, c.y, r.output, m.rot)) m.out--;
  }
  const working = m.prog >= 0;
  m.status = working ? 'work' : m.out + r.count > outCapOf(r.count) ? 'block' : 'starve';
  m.util += ((working ? 1 : 0) - m.util) * UTIL_A;
}

function tickInstance(grid: Grid, ctx: TickCtx, inst: InstanceE) {
  if (inst.flash > 0) inst.flash--;
  const v = ctx.getVersion(inst.moduleId, inst.version);
  if (!v) return;
  const card = v.card;
  const f = inst.flow;
  let ok = true;
  for (const inp of card.inputs) {
    const need = inp.rate / TICKS_PER_MIN;
    if ((f.inBuf[inp.port] ?? 0) < need - 1e-9) {
      ok = false; f.status = 'starve'; f.reason = inp.item; break;
    }
  }
  if (ok) {
    for (const o of card.outputs) {
      if ((f.outAcc[`${o.port}|${o.item}`] ?? 0) >= outCap(o.rate)) {
        ok = false; f.status = 'block'; f.reason = o.item; break;
      }
    }
  }
  if (ok) {
    for (const inp of card.inputs) f.inBuf[inp.port] = (f.inBuf[inp.port] ?? 0) - inp.rate / TICKS_PER_MIN;
    for (const o of card.outputs) {
      const k = `${o.port}|${o.item}`;
      f.outAcc[k] = (f.outAcc[k] ?? 0) + o.rate / TICKS_PER_MIN;
    }
    f.status = 'work'; f.reason = '';
  }
  f.util += ((ok ? 1 : 0) - f.util) * UTIL_A;

  const ports = instancePorts(inst, ctx);
  const used = new Set<string>();
  for (const o of card.outputs) {
    if (used.has(o.port)) continue;
    const k = `${o.port}|${o.item}`;
    if ((f.outAcc[k] ?? 0) < 1) continue;
    const p = ports.find((pp) => pp.id === o.port);
    if (!p) continue;
    used.add(o.port);
    if (offer(grid, ctx, p.ax + DX[p.outward], p.ay + DY[p.outward], o.item, p.outward)) f.outAcc[k] -= 1;
  }
}

export function tickGrid(grid: Grid, ctx: TickCtx) {
  // Kopia av listan så att borttagningar under tick inte stör ordningen.
  for (const e of grid.entities.slice()) {
    switch (e.kind) {
      case 'belt':
        if (e.item === null) break;
        if (e.prog < tuning.beltStep) e.prog++;
        if (e.prog >= tuning.beltStep && offer(grid, ctx, e.x + DX[e.rot], e.y + DY[e.rot], e.item, e.rot)) {
          e.item = null; e.prog = 0;
        }
        break;
      case 'bridge':
        for (const l of e.lanes) {
          if (!l) continue;
          if (l.prog < tuning.beltStep) l.prog++;
          if (l.prog >= tuning.beltStep && offer(grid, ctx, e.x + DX[l.dir], e.y + DY[l.dir], l.item, l.dir)) e.lanes[l.dir % 2] = null;
        }
        break;
      case 'splitter': {
        if (e.item === null) break;
        const dirs: Dir[] = [e.rot, left(e.rot), right(e.rot)];
        for (let k = 0; k < 3; k++) {
          const d = dirs[(e.ptr + k) % 3];
          if (offer(grid, ctx, e.x + DX[d], e.y + DY[d], e.item, d)) {
            e.item = null; e.ptr = (e.ptr + k + 1) % 3; break;
          }
        }
        break;
      }
      case 'sorter': {
        if (e.item === null) break;
        const d = e.item === e.filter ? left(e.rot) : e.rot;
        if (offer(grid, ctx, e.x + DX[d], e.y + DY[d], e.item, d)) e.item = null;
        break;
      }
      case 'machine':
        tickMachine(grid, ctx, e);
        break;
      case 'source': {
        const infinite = e.role === 'test';
        if (e.rate > 0) {
          e.acc += e.rate / TICKS_PER_MIN;
          while (e.acc >= 1) { e.acc -= 1; if (e.stock < e.cap) e.stock++; }
        }
        if ((infinite || e.stock >= 1) &&
            offer(grid, ctx, e.x + DX[e.rot], e.y + DY[e.rot], e.item, e.rot)) {
          if (!infinite) e.stock--;
          e.emitted++;
        }
        break;
      }
      case 'drill': {
        if (!e.item) break;
        let working = e.out < 2 && !e.empty;
        if (working) {
          e.prog++;
          if (e.prog >= tuning.drillTicks) {
            e.prog = 0;
            // malmen tas ur fältet under borren; tar den slut stannar borren
            if (!ctx.drillTake || ctx.drillTake(e)) e.out++;
            else working = false;
          }
        }
        if (e.out > 0) {
          const c = machineOutputCell(e);
          if (offer(grid, ctx, c.x, c.y, e.item, e.rot)) e.out--;
        }
        e.util += ((working ? 1 : 0) - e.util) * UTIL_A;
        break;
      }
      case 'workbench':
        break;
      case 'sink':
        break;
      case 'instance':
        tickInstance(grid, ctx, e);
        break;
    }
  }
}
