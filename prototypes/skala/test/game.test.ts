import { describe, expect, it } from 'vitest';
import { ORDERS, TICKS_PER_MIN } from '../src/sim/balance';
import {
  applyReseal, build, loadHatch, newGame, openModule, oreAt, placeCopy, seal, setMining, tick, workbench, type GameState,
} from '../src/sim/game';
import { addEntity, makeBelt, makeSink, makeSource } from '../src/sim/grid';
import type { InstanceE } from '../src/sim/types';
import { motorLine } from './fixtures';

function loadBench(s: GameState, extra = false) {
  const l = motorLine(extra);
  for (const e of s.bench.grid.entities.slice()) {
    if (e.kind !== 'source' && e.kind !== 'sink') s.bench.grid.entities.splice(s.bench.grid.entities.indexOf(e), 1);
  }
  s.bench.grid.rev++;
  for (const e of l.entities) {
    const { id: _id, ...rest } = e;
    void _id;
    addEntity(s.bench.grid, rest as never);
  }
}

const at = (s: GameState, x: number, y: number) => { s.player.x = x; s.player.y = y; };

function readyForFloor() {
  const s = newGame();
  s.unlocks.push('belt', 'montering', 'recipe:motor', 'splitter', 'floor');
  s.orderIdx = 3;
  loadBench(s);
  return s;
}

const copies = (s: GameState) => s.floor.entities.filter((e): e is InstanceE => e.kind === 'instance');

describe('bänkfasen i världen', () => {
  it('gubben bryter malm inom räckhåll', () => {
    const s = newGame();
    // hitta en malmruta i metallfältet
    let cell = { x: 27, y: 9 };
    for (let y = 5; y < 14; y++) for (let x = 23; x < 32; x++) if (oreAt(s, x, y) === 'metall') cell = { x, y };
    expect(setMining(s, cell)).toMatch(/långt/); // för långt bort från start
    at(s, cell.x - 2, cell.y + 0.5);
    expect(setMining(s, cell)).toBeNull();
    for (let i = 0; i < 12 * 5; i++) tick(s);
    expect(s.store.metall).toBe(5);
  });

  it('malm i luckan blir plåt i Förrådet via startpaketet', () => {
    const s = newGame();
    s.store.metall = 10;
    expect(loadHatch(s, -1, 1)).toBe(true);
    expect(s.store.metall).toBe(0);
    for (let i = 0; i < 20 * 30; i++) tick(s);
    expect(s.store.plat).toBeGreaterThanOrEqual(9);
    expect(s.orderCount + (s.orderIdx > 0 ? 10 : 0)).toBeGreaterThanOrEqual(9);
  });

  it('band i världen matar bänkens lucka', () => {
    const s = newGame();
    const wb = workbench(s);
    // metallporten sitter på bänkens västra sida, översta rutan
    addEntity(s.floor, makeSource(wb.x - 2, wb.y, 1, 'metall', 'test', 0, 0, 0));
    addEntity(s.floor, makeBelt(wb.x - 1, wb.y, 1));
    for (let i = 0; i < 20 * 20; i++) tick(s);
    expect(s.store.plat ?? 0).toBeGreaterThan(5);
  });

  it('en borr på malm matar ett band', () => {
    const s = newGame();
    s.unlocks.push('drill');
    s.store = { plat: 20, trad: 10 };
    let cell = { x: 27, y: 9 };
    for (let y = 5; y < 14; y++) for (let x = 23; x < 32; x++) if (oreAt(s, x, y) === 'metall' && oreAt(s, x + 1, y + 1) === 'metall') cell = { x, y };
    at(s, cell.x - 3, cell.y + 0.5);
    expect(build(s, 'floor', { kind: 'drill' }, cell.x, cell.y, 1)).toBeNull();
    expect(build(s, 'floor', { kind: 'belt' }, cell.x + 2, cell.y, 1)).toBeNull();
    for (let i = 0; i < 20 * 10; i++) tick(s);
    const d = s.floor.entities.find((e) => e.kind === 'drill');
    expect(d && d.kind === 'drill' && d.item).toBe('metall');
  });

  it('borren kräver malm och maskiner byggs inte i världen', () => {
    const s = newGame();
    s.unlocks.push('drill');
    s.store = { plat: 20, trad: 10 };
    at(s, 12.5, 18.5);
    expect(build(s, 'floor', { kind: 'drill' }, 14, 20, 1)).toMatch(/malm/);
    expect(build(s, 'floor', { kind: 'machine', mtype: 'press' }, 14, 20, 1)).toMatch(/arbetsbänken/);
  });
});

describe('försegling', () => {
  it('första förseglingen öppnar golvet och ger en gratis kopia', () => {
    const s = readyForFloor();
    const r = seal(s);
    expect(r.error).toBeUndefined();
    expect(s.phase).toBe('floor');
    at(s, 8, 4);
    expect(s.library[0].versions[0].card.outputs[0]).toMatchObject({ item: 'motor', rate: 12 });
    expect(r.removedPorts).toEqual(['3:5']); // kiselporten användes inte
    expect(s.bench.editing).toBeNull();
    expect(placeCopy(s, r.moduleId!, 2, 2, 0)).toBeNull();
    expect(s.freeCopies).toBe(0);
    // nästa kopia kostar
    expect(placeCopy(s, r.moduleId!, 9, 2, 0)).toMatch(/räcker inte/);
  });

  it('en kopia i världen levererar motorer till lastkajen', () => {
    const s = readyForFloor();
    const { moduleId } = seal(s);
    at(s, 8, 8);
    // låda 5x4 vid (2,2): V:1 -> (2,2), V:3 -> (2,3), Ö:3 -> (6,3)
    expect(placeCopy(s, moduleId!, 2, 2, 0)).toBeNull();
    addEntity(s.floor, makeSource(0, 2, 1, 'metall', 'test', 0, 0, 0));
    addEntity(s.floor, makeBelt(1, 2, 1));
    addEntity(s.floor, makeSource(0, 3, 1, 'koppar', 'test', 0, 0, 0));
    addEntity(s.floor, makeBelt(1, 3, 1));
    addEntity(s.floor, makeBelt(7, 3, 1));
    const sink = addEntity(s.floor, makeSink(8, 3, 1, 'store'));
    void sink;
    const before = s.store.motor ?? 0;
    for (let i = 0; i < TICKS_PER_MIN * 3; i++) tick(s);
    expect((s.store.motor ?? 0) - before).toBeGreaterThan(25);
  });
});

describe('ändring i originalet', () => {
  function withTwoCopies() {
    const s = readyForFloor();
    const { moduleId } = seal(s);
    at(s, 7, 5);
    placeCopy(s, moduleId!, 0, 0, 0);
    s.store = { plat: 200, trad: 100 };
    placeCopy(s, moduleId!, 0, 6, 0);
    openModule(s, moduleId!);
    loadBench(s, true); // lägg till ett dragverk och fyra band
    s.bench.ports.push({ edge: 3, offset: 5, dir: 'in', item: 'koppar' });
    return { s, moduleId: moduleId! };
  }

  it('förhandsvisningen visar kostnad per kopia och antal kopior', () => {
    const { s } = withTwoCopies();
    const r = seal(s);
    expect(r.preview?.copies).toBe(2);
    expect(r.preview?.costPerCopy).toEqual({ plat: 8, trad: 2 });
  });

  it('uppdateringen sprids som en våg till alla kopior', () => {
    const { s } = withTwoCopies();
    const r = seal(s);
    applyReseal(s, r.preview!, 'update');
    expect(copies(s).every((c) => c.pendingVersion === 2)).toBe(true);
    for (let i = 0; i < 40; i++) tick(s);
    expect(copies(s).every((c) => c.version === 2)).toBe(true);
  });

  it('vågen väntar när Förrådet inte räcker', () => {
    const { s } = withTwoCopies();
    s.store = { plat: 8, trad: 2 }; // räcker till en kopia
    const r = seal(s);
    applyReseal(s, r.preview!, 'update');
    for (let i = 0; i < 100; i++) tick(s);
    expect(copies(s).map((c) => c.version).sort()).toEqual([1, 2]);
    s.store = { plat: 8, trad: 2 };
    for (let i = 0; i < 20; i++) tick(s);
    expect(copies(s).every((c) => c.version === 2)).toBe(true);
  });

  it('förgrening lämnar originalet och kopiorna orörda', () => {
    const { s, moduleId } = withTwoCopies();
    const r = seal(s);
    const forkId = applyReseal(s, r.preview!, 'fork');
    expect(forkId).not.toBe(moduleId);
    expect(s.library.find((m) => m.id === moduleId)!.versions).toHaveLength(1);
    expect(copies(s).every((c) => c.pendingVersion === null && c.version === 1)).toBe(true);
  });
});

describe('flödesbeställningar', () => {
  it('beställning 4 klaras när 45 motorer/min hålls i 2 minuter', () => {
    const s = readyForFloor();
    seal(s);
    // en provkälla med motorer direkt in i utkajen på (24,4)
    addEntity(s.floor, makeSource(50, 17, 1, 'motor', 'test', 0, 0, 0));
    addEntity(s.floor, makeBelt(51, 17, 1));
    expect(ORDERS[s.orderIdx].id).toBe(4);
    for (let i = 0; i < TICKS_PER_MIN * 2; i++) tick(s);
    expect(s.orderIdx).toBe(3); // takten har inte hållits i två minuter än
    for (let i = 0; i < TICKS_PER_MIN * 1.5; i++) tick(s);
    expect(s.orderIdx).toBe(4);
    expect(s.unlocks).toContain('ugn');
    expect(s.store.plat).toBeGreaterThanOrEqual(120);
  });

  it('takten nollställs om flödet bryts', () => {
    const s = readyForFloor();
    seal(s);
    const src = addEntity(s.floor, makeSource(50, 17, 1, 'motor', 'test', 0, 0, 0));
    addEntity(s.floor, makeBelt(51, 17, 1));
    for (let i = 0; i < TICKS_PER_MIN * 1.5; i++) tick(s);
    expect(s.flowHold).toBeGreaterThan(0);
    s.floor.entities.splice(s.floor.entities.indexOf(src), 1);
    s.floor.rev++;
    for (let i = 0; i < TICKS_PER_MIN; i++) tick(s);
    expect(s.flowHold).toBe(0);
    expect(s.orderIdx).toBe(3);
  });
});

describe('sparning', () => {
  it('ett sparat spel kan läsas in igen och v0.1-sparningar avvisas', async () => {
    const { serialize, deserialize } = await import('../src/sim/game');
    const s = readyForFloor();
    seal(s);
    const back = deserialize(serialize(s))!;
    expect(back.phase).toBe('floor');
    expect(back.library).toHaveLength(1);
    expect(back.ore.length).toBe(160 * 132);
    expect(deserialize(serialize(s).replace('"saveVersion":2', '"saveVersion":1'))).toBeNull();
  });
});
