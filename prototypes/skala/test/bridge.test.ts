import { describe, expect, it } from 'vitest';
import { TICKS_PER_MIN } from '../src/sim/balance';
import { build, newGame } from '../src/sim/game';
import { addEntity, entityAt, makeBelt, makeBridge, makeSink, makeSource, newGrid, tickGrid } from '../src/sim/grid';
import { cleanCopy } from '../src/sim/module';
import type { Dir, SimCtx, SinkE } from '../src/sim/types';

const none: SimCtx = { getVersion: () => undefined };
const E: Dir = 1, S: Dir = 2;

function cross() {
  // metall öster ut längs rad 2, koppar söder ut längs kolumn 2, bro i (2,2)
  const g = newGrid();
  addEntity(g, makeSource(0, 2, E, 'metall', 'test', 0, 0, 0));
  addEntity(g, makeBelt(1, 2, E));
  addEntity(g, makeBelt(3, 2, E));
  const east = addEntity<SinkE>(g, makeSink(4, 2, E, 'test'));
  addEntity(g, makeSource(2, 0, S, 'koppar', 'test', 0, 0, 0));
  addEntity(g, makeBelt(2, 1, S));
  addEntity(g, makeBelt(2, 3, S));
  const south = addEntity<SinkE>(g, makeSink(2, 4, S, 'test'));
  addEntity(g, makeBridge(2, 2));
  return { g, east, south };
}

describe('bandbro', () => {
  it('två band korsar utan att blandas, båda i full fart', () => {
    const { g, east, south } = cross();
    for (let i = 0; i < TICKS_PER_MIN; i++) tickGrid(g, none);
    const m0 = east.counts.metall ?? 0, k0 = south.counts.koppar ?? 0;
    for (let i = 0; i < TICKS_PER_MIN; i++) tickGrid(g, none);
    expect((east.counts.metall ?? 0) - m0).toBe(120);
    expect((south.counts.koppar ?? 0) - k0).toBe(120);
    expect(east.counts.koppar).toBeUndefined();
    expect(south.counts.metall).toBeUndefined();
  });

  it('läggs ovanpå ett befintligt band och betalar mellanskillnaden', () => {
    const s = newGame();
    s.unlocks.push('bridge');
    s.store.plat = 20;
    s.player.x = 12.5; s.player.y = 18.5;
    expect(build(s, 'floor', { kind: 'belt' }, 14, 22, E)).toBeNull();
    expect(build(s, 'floor', { kind: 'bridge' }, 14, 22, 0)).toBeNull();
    expect(entityAt(s.floor, 14, 22)?.kind).toBe('bridge');
    expect(s.store.plat).toBe(20 - 1 - 4 + 1);
  });

  it('följer med i en ren kopia, tömd på varor', () => {
    const { g } = cross();
    for (let i = 0; i < 40; i++) tickGrid(g, none);
    const br = cleanCopy(g.entities).find((e) => e.kind === 'bridge');
    expect(br && br.kind === 'bridge' && br.lanes).toEqual([null, null]);
  });
});
