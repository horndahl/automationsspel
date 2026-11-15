import { describe, expect, it } from 'vitest';
import { TICKS_PER_MIN, inWorld } from '../src/sim/balance';
import {
  build, deserialize, maxFrame, newGame, oreAt, oreKind, oreLeft, researchState, serialize, setFrame, setMining,
  startResearch, stopResearch, tick,
} from '../src/sim/game';
import { addEntity, makeBelt, makeSink, makeSource, tuning } from '../src/sim/grid';
import type { DrillE, SinkE } from '../src/sim/types';

const run = (s: ReturnType<typeof newGame>, n: number) => { for (let i = 0; i < n; i++) tick(s); };

describe('större karta och ändlig malm', () => {
  it('världen är större och den gamla delen ligger kvar', () => {
    expect(inWorld(-100, -40)).toBe(true);
    expect(inWorld(55, 83)).toBe(true);
    expect(inWorld(56, 0)).toBe(false);
    const s = newGame();
    expect(oreAt(s, 27, 9)).toBe('metall');
    let far = 0;
    for (let y = -48; y < 84; y++) for (let x = -104; x < -40; x++) far += oreLeft(s, x, y);
    expect(far).toBeGreaterThan(200000);
    s.store = { plat: 50 };
    s.player.x = -28; s.player.y = 6;
    expect(build(s, 'floor', { kind: 'belt' }, -30, 5, 1)).toBeNull();
    s.player.x = 55; s.player.y = 6;
    expect(build(s, 'floor', { kind: 'belt' }, 60, 5, 1)).toMatch(/Utanf/);
  });

  it('brytning för hand tar malm ur rutan', () => {
    const s = newGame();
    s.player.x = 27.5; s.player.y = 13.5;
    const before = oreLeft(s, 27, 9);
    expect(before).toBeGreaterThanOrEqual(100);
    setMining(s, { x: 27, y: 9 });
    run(s, 12 * 5);
    expect(before - oreLeft(s, 27, 9)).toBe(5);
  });

  it('en borr tömmer rutorna under sig och stannar', () => {
    const s = newGame();
    s.unlocks.push('drill');
    s.store = { plat: 50, trad: 20 };
    let spot: { x: number; y: number } | null = null;
    for (let y = 5; y < 13 && !spot; y++) for (let x = 23; x < 31 && !spot; x++) {
      if ([0, 1].every((dx) => [0, 1].every((dy) => oreAt(s, x + dx, y + dy) === 'metall'))) spot = { x, y };
    }
    expect(spot).not.toBeNull();
    const { x, y } = spot!;
    s.player.x = x + 1; s.player.y = y + 4;
    expect(build(s, 'floor', { kind: 'drill' }, x, y, 1)).toBeNull();
    // lämna två malm i varje ruta
    s.oreUsed = {};
    let total = 0;
    for (let dy = 0; dy < 2; dy++) for (let dx = 0; dx < 2; dx++) {
      const left = oreLeft(s, x + dx, y + dy);
      const i = (y + dy + 48) * 160 + (x + dx + 104);
      s.oreUsed[i] = left - 2;
      total += 2;
    }
    const sink = addEntity<SinkE>(s.floor, makeSink(x + 2, y, 1, 'test'));
    run(s, TICKS_PER_MIN);
    const drill = s.floor.entities.find((e): e is DrillE => e.kind === 'drill')!;
    expect(sink.counts.metall).toBe(total);
    expect(drill.empty).toBe(true);
    expect(oreAt(s, x, y)).toBeNull();
    expect(oreKind(s, x, y)).toBe('metall');
    const back = deserialize(serialize(s))!;
    expect(oreLeft(back, x, y)).toBe(0);
  });
});

describe('forskning', () => {
  it('betalas ur ryggsäcken, kan avbrytas och ger effekter', () => {
    const s = newGame();
    s.store = { motor: 200, stal: 100, plat: 200, trad: 100 };
    expect(startResearch(s, 'band1')).not.toBeNull(); // stängd före första förseglingen
    s.phase = 'floor';
    expect(startResearch(s, 'band2')).not.toBeNull(); // kräver band1
    expect(researchState(s, 'band2')).toBe('locked');
    expect(startResearch(s, 'band1')).toBeNull();
    run(s, 100);
    expect(s.researchPaid?.motor ?? 0).toBeGreaterThan(0);
    stopResearch(s);
    expect(s.store.motor).toBe(200);
    startResearch(s, 'band1');
    run(s, 300);
    expect(s.researchDone).toContain('band1');
    expect(s.store.motor).toBe(160);
    expect(tuning.beltStep).toBe(8);

    addEntity(s.floor, makeSource(-20, 60, 1, 'metall', 'test', 0, 0, 0));
    for (let x = -19; x < -14; x++) addEntity(s.floor, makeBelt(x, 60, 1));
    const sink = addEntity<SinkE>(s.floor, makeSink(-14, 60, 1, 'test'));
    run(s, TICKS_PER_MIN);
    const b0 = sink.counts.metall ?? 0;
    run(s, TICKS_PER_MIN);
    expect((sink.counts.metall ?? 0) - b0).toBe(150);

    startResearch(s, 'borr1');
    run(s, 300);
    expect(tuning.drillTicks).toBe(TICKS_PER_MIN / 45);
    startResearch(s, 'ram1');
    run(s, 900);
    expect(maxFrame(s)).toEqual({ w: 12, h: 9 });
    expect(setFrame(s, 12, 9)).toBeNull();
    const fc = s.freeCopies;
    startResearch(s, 'frikopior');
    run(s, 400);
    expect(s.freeCopies).toBe(fc + 2);
    const back = deserialize(serialize(s))!;
    expect(back.researchDone).toContain('ram1');
    tick(newGame()); // nollställ takterna för andra tester
  });
});
