import {
  LOGISTICS_COST, MACHINES, MEASURE_TICKS, MEASURE_WARMUP, TICKS_PER_MIN, type Item,
} from './balance';
import { benchPortCell, boxSize } from './geometry';
import { addEntity, makeSink, makeSource, newGrid, tickGrid } from './grid';
import {
  opposite, portId,
  type Card, type CardFlow, type Entity, type Grid, type PortDef, type SimCtx, type SinkE, type SourceE,
} from './types';

export type Cost = Partial<Record<Item, number>>;

export function entityCost(e: Entity): Cost {
  switch (e.kind) {
    case 'machine': return MACHINES[e.mtype].cost;
    case 'belt': return LOGISTICS_COST.belt;
    case 'splitter': return LOGISTICS_COST.splitter;
    case 'sorter': return LOGISTICS_COST.sorter;
    case 'bridge': return LOGISTICS_COST.bridge;
    case 'drill': return LOGISTICS_COST.drill;
    default: return {};
  }
}

export function addCost(a: Cost, b: Cost, k = 1): Cost {
  const r: Cost = { ...a };
  for (const [it, n] of Object.entries(b) as [Item, number][]) r[it] = (r[it] ?? 0) + n * k;
  return r;
}

export function bom(entities: Entity[]): Cost {
  let c: Cost = {};
  for (const e of entities) c = addCost(c, entityCost(e));
  return c;
}

export function costDiff(next: Cost, prev: Cost): Cost {
  const r = addCost(next, prev, -1);
  for (const k of Object.keys(r) as Item[]) if (r[k] === 0) delete r[k];
  return r;
}

/** Kopiera bänkens innehåll och nollställ allt tillstånd (varor, buffertar). */
export function cleanCopy(entities: Entity[]): Entity[] {
  return entities
    .filter((e) => e.kind === 'machine' || e.kind === 'belt' || e.kind === 'splitter' || e.kind === 'sorter' || e.kind === 'bridge')
    .map((e) => {
      const c = JSON.parse(JSON.stringify(e)) as Entity;
      if (c.kind === 'belt') { c.item = null; c.prog = 0; }
      if (c.kind === 'splitter') { c.item = null; c.ptr = 0; }
      if (c.kind === 'sorter') c.item = null;
      if (c.kind === 'bridge') c.lanes = [null, null];
      if (c.kind === 'machine') { c.inBuf = {}; c.out = 0; c.prog = -1; c.util = 0; c.status = 'idle'; c.missing = null; }
      return c;
    });
}

/** Ett fristående rutnät där inportarna matas obegränsat och utportarna tömmer obegränsat. */
export function buildTestGrid(frame: { w: number; h: number }, entities: Entity[], ports: PortDef[]): Grid {
  const g = newGrid();
  for (const e of cleanCopy(entities)) {
    const { id: _id, ...rest } = e;
    void _id;
    addEntity(g, rest as never);
  }
  for (const p of ports) {
    const c = benchPortCell(p, frame);
    if (p.dir === 'in' && p.item) addEntity<SourceE>(g, makeSource(c.x, c.y, opposite(p.edge), p.item, 'test', 0, 0, 0, portId(p)));
    if (p.dir === 'out') addEntity<SinkE>(g, makeSink(c.x, c.y, p.edge, 'test', portId(p)));
  }
  return g;
}

const noModules: SimCtx = { getVersion: () => undefined };

export interface Measurement {
  card: Card;
  unusedPorts: string[];
}

/** Provkör modulen i 10 simulerade minuter och räkna fram dess recept. */
export function measure(frame: { w: number; h: number }, entities: Entity[], ports: PortDef[]): Measurement {
  const g = buildTestGrid(frame, entities, ports);
  const sources = g.entities.filter((e): e is SourceE => e.kind === 'source');
  const sinks = g.entities.filter((e): e is SinkE => e.kind === 'sink');
  let snapIn = new Map<string, number>();
  let snapOut = new Map<string, number>();
  for (let t = 0; t < MEASURE_TICKS; t++) {
    if (t === MEASURE_WARMUP) {
      snapIn = new Map(sources.map((s) => [s.portId!, s.emitted]));
      snapOut = new Map();
      for (const s of sinks) for (const [it, n] of Object.entries(s.counts)) snapOut.set(`${s.portId}|${it}`, n!);
    }
    tickGrid(g, noModules);
  }
  const minutes = (MEASURE_TICKS - MEASURE_WARMUP) / TICKS_PER_MIN;
  const round = (x: number) => Math.round(x * 100) / 100;
  const inputs: CardFlow[] = [];
  const outputs: CardFlow[] = [];
  for (const s of sources) {
    const rate = round((s.emitted - (snapIn.get(s.portId!) ?? 0)) / minutes);
    if (rate > 0) inputs.push({ port: s.portId!, item: s.item, rate });
  }
  for (const s of sinks) {
    for (const [it, n] of Object.entries(s.counts) as [Item, number][]) {
      const rate = round((n - (snapOut.get(`${s.portId}|${it}`) ?? 0)) / minutes);
      if (rate > 0) outputs.push({ port: s.portId!, item: it, rate });
    }
  }
  const used = new Set([...inputs.map((i) => i.port), ...outputs.map((o) => o.port)]);
  const clean = cleanCopy(entities);
  return {
    card: {
      inputs, outputs,
      cost: bom(clean),
      box: boxSize(frame),
      machines: clean.filter((e) => e.kind === 'machine').length,
    },
    unusedPorts: ports.map(portId).filter((id) => !used.has(id)),
  };
}
