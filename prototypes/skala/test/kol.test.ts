import { describe, expect, it } from 'vitest';
import { TICKS_PER_MIN } from '../src/sim/balance';
import { currentSideOrder, deserialize, hasUnlock, newGame, oreAt, serialize, tick, toolUnlocked } from '../src/sim/game';
import { addEntity, makeBelt, makeMachine, makeSink, makeSource, newGrid, tickGrid, verbLocks } from '../src/sim/grid';
import { measure } from '../src/sim/module';
import type { Dir, PortDef, SimCtx, SinkE } from '../src/sim/types';

const none: SimCtx = { getVersion: () => undefined };
const E: Dir = 1, S: Dir = 2, N: Dir = 0;
const run = (g: ReturnType<typeof newGrid>, n: number) => { for (let i = 0; i < n; i++) tickGrid(g, none); };

function steelLine() {
  const g = newGrid();
  addEntity(g, makeBelt(0, 1, E));
  addEntity(g, makeBelt(1, 1, E));
  addEntity(g, makeMachine('smaltverk', 2, 1, E));
  addEntity(g, makeBelt(0, 3, E));
  addEntity(g, makeBelt(1, 3, E));
  addEntity(g, makeBelt(2, 3, N));
  for (let x = 4; x < 9; x++) addEntity(g, makeBelt(x, 1, E));
  addEntity(g, makeBelt(9, 1, S));
  addEntity(g, makeBelt(9, 2, S));
  addEntity(g, makeBelt(9, 3, E));
  const ports: PortDef[] = [
    { edge: 3, offset: 1, dir: 'in', item: 'metall' },
    { edge: 3, offset: 3, dir: 'in', item: 'kol' },
    { edge: 1, offset: 3, dir: 'out', item: null },
  ];
  return { frame: { w: 10, h: 8 }, entities: g.entities, ports };
}

describe('kolgrenen', () => {
  it('dragverket ställer om sig: kol blir 20 kolfiber per minut', () => {
    verbLocks.locked = new Set();
    const g = newGrid();
    addEntity(g, makeSource(0, 0, E, 'kol', 'test', 0, 0, 0));
    addEntity(g, makeBelt(1, 0, E));
    addEntity(g, makeMachine('dragverk', 2, 0, E));
    addEntity(g, makeBelt(3, 0, E));
    const sink = addEntity<SinkE>(g, makeSink(4, 0, E, 'test'));
    run(g, TICKS_PER_MIN);
    const before = sink.counts.kolfiber ?? 0;
    run(g, TICKS_PER_MIN);
    expect((sink.counts.kolfiber ?? 0) - before).toBe(20);
    expect(sink.counts.trad).toBeUndefined();
  });

  it('tråd av folie kräver ritningen och ger 90 tråd av 30 koppar', () => {
    for (const locked of [true, false]) {
      verbLocks.locked = new Set(locked ? ['folie' as const] : []);
      const g = newGrid();
      addEntity(g, makeSource(0, 0, E, 'koppar', 'test', 0, 0, 0));
      addEntity(g, makeBelt(1, 0, E));
      addEntity(g, makeMachine('press', 2, 0, E));
      addEntity(g, makeBelt(3, 0, E));
      addEntity(g, makeMachine('dragverk', 4, 0, E));
      addEntity(g, makeBelt(5, 0, E));
      const sink = addEntity<SinkE>(g, makeSink(6, 0, E, 'test'));
      run(g, TICKS_PER_MIN * 2);
      const before = sink.counts.trad ?? 0;
      run(g, TICKS_PER_MIN);
      if (locked) expect(Object.keys(sink.counts)).toHaveLength(0);
      else expect((sink.counts.trad ?? 0) - before).toBe(90);
    }
    verbLocks.locked = new Set();
  });

  it('stållinjen mäts till 15 stål per minut av 30 metall och 15 kol', () => {
    const l = steelLine();
    const m = measure(l.frame, l.entities, l.ports);
    const out = m.card.outputs.filter((o) => o.item === 'stal');
    expect(out).toHaveLength(1);
    expect(out[0].rate).toBeCloseTo(15, 0);
    const ins = Object.fromEntries(m.card.inputs.map((i) => [i.item, i.rate]));
    expect(ins.metall).toBeCloseTo(30, 0);
    expect(ins.kol).toBeCloseTo(15, 0);
  });

  it('första kolet öppnar smältverket och Bergslaget, och 20 stål ger ritningarna', () => {
    const s = newGame();
    expect(currentSideOrder(s)).toBeNull();
    expect(toolUnlocked(s, { kind: 'machine', mtype: 'smaltverk' })).toBe(false);
    let kol = 0;
    for (let y = 0; y < 8; y++) for (let x = 10; x < 22; x++) if (oreAt(s, x, y) === 'kol') kol++;
    expect(kol).toBeGreaterThan(10);
    s.store.kol = 1;
    tick(s);
    expect(hasUnlock(s, 'smaltverk')).toBe(true);
    expect(currentSideOrder(s)?.item).toBe('stal');
    s.sideCount = 20;
    tick(s);
    expect(s.sideIdx).toBe(1);
    expect(hasUnlock(s, 'recipe:motor_stal')).toBe(true);
    const s2 = deserialize(serialize(s))!;
    expect(s2.sideIdx).toBe(1);
  });
});
