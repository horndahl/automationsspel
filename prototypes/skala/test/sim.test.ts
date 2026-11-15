import { describe, expect, it } from 'vitest';
import { TICKS_PER_MIN } from '../src/sim/balance';
import { boxPorts, boxSize, portCollisions } from '../src/sim/geometry';
import {
  addEntity, makeBelt, makeInstance, makeMachine, makeSink, makeSource, newGrid, tickGrid,
} from '../src/sim/grid';
import { bom, measure } from '../src/sim/module';
import type { Dir, ModuleVersion, SimCtx, SinkE } from '../src/sim/types';
import { motorLine } from './fixtures';

const none: SimCtx = { getVersion: () => undefined };
const E: Dir = 1;

function run(g: ReturnType<typeof newGrid>, ticks: number, ctx: SimCtx = none) {
  for (let i = 0; i < ticks; i++) tickGrid(g, ctx);
}

describe('recept och band', () => {
  it('ett band flyttar 120 varor per minut', () => {
    const g = newGrid();
    addEntity(g, makeSource(0, 0, E, 'metall', 'test', 0, 0, 0));
    for (let x = 1; x <= 5; x++) addEntity(g, makeBelt(x, 0, E));
    const sink = addEntity<SinkE>(g, makeSink(6, 0, E, 'test'));
    run(g, TICKS_PER_MIN); // värm upp
    const before = sink.counts.metall ?? 0;
    run(g, TICKS_PER_MIN);
    expect((sink.counts.metall ?? 0) - before).toBe(120);
  });

  it('en press gör 30 plåt per minut', () => {
    const g = newGrid();
    addEntity(g, makeSource(0, 0, E, 'metall', 'test', 0, 0, 0));
    addEntity(g, makeBelt(1, 0, E));
    addEntity(g, makeMachine('press', 2, 0, E));
    addEntity(g, makeBelt(3, 0, E));
    const sink = addEntity<SinkE>(g, makeSink(4, 0, E, 'test'));
    run(g, TICKS_PER_MIN);
    const before = sink.counts.plat ?? 0;
    run(g, TICKS_PER_MIN);
    expect((sink.counts.plat ?? 0) - before).toBe(30);
  });

  it('en vara som maskinen inte vill ha blockerar bandet', () => {
    const g = newGrid();
    // koppar matas in från sidan på metallbandet före pressen
    addEntity(g, makeSource(0, 0, E, 'metall', 'test', 0, 0, 0));
    addEntity(g, makeBelt(1, 0, E));
    addEntity(g, makeBelt(2, 0, E));
    addEntity(g, makeSource(2, 1, 0, 'koppar', 'test', 0, 0, 0));
    addEntity(g, makeMachine('press', 3, 0, E));
    addEntity(g, makeBelt(4, 0, E));
    const sink = addEntity<SinkE>(g, makeSink(5, 0, E, 'test'));
    run(g, TICKS_PER_MIN * 2);
    const before = sink.counts.plat ?? 0;
    run(g, TICKS_PER_MIN);
    expect((sink.counts.plat ?? 0) - before).toBe(0);
  });
});

describe('försegling och mätning', () => {
  it('motorlinjen mäts till 12 motorer per minut', () => {
    const l = motorLine();
    const m = measure(l.frame, l.entities, l.ports);
    expect(m.card.outputs).toEqual([{ port: '1:3', item: 'motor', rate: 12 }]);
    expect(m.card.inputs.find((i) => i.item === 'metall')?.rate).toBe(12);
    expect(m.card.inputs.find((i) => i.item === 'koppar')?.rate).toBe(18);
    expect(m.card.box).toEqual({ w: 5, h: 4 });
    expect(m.card.machines).toBe(3);
    expect(m.unusedPorts).toEqual([]);
  });

  it('samma layout ger alltid samma kort', () => {
    const l = motorLine();
    const a = measure(l.frame, l.entities, l.ports);
    const b = measure(l.frame, l.entities, l.ports);
    expect(a).toEqual(b);
  });

  it('kostnaden är summan av maskiner och band', () => {
    const l = motorLine();
    // press 5p, dragverk 4p+2t, montering 6p+6t, 13 band
    expect(bom(l.entities)).toEqual({ plat: 5 + 4 + 6 + 13, trad: 8 });
  });

  it('oanvända portar rapporteras', () => {
    const l = motorLine();
    l.ports.push({ edge: 3, offset: 5, dir: 'in', item: 'kisel' });
    const m = measure(l.frame, l.entities, l.ports);
    expect(m.unusedPorts).toEqual(['3:5']);
  });
});

describe('lådans geometri', () => {
  it('lådan är halva ramen, avrundat uppåt', () => {
    expect(boxSize({ w: 10, h: 8 })).toEqual({ w: 5, h: 4 });
    expect(boxSize({ w: 5, h: 3 })).toEqual({ w: 3, h: 2 });
  });

  it('portarna följer med när lådan roteras', () => {
    const frame = { w: 10, h: 8 };
    const ports = [{ edge: 3 as Dir, offset: 1, dir: 'in' as const, item: 'metall' as const }];
    expect(boxPorts(frame, ports, 0)[0]).toMatchObject({ cx: 0, cy: 0, outward: 3 });
    // vridet ett kvarts varv medurs: vänster kant blir övre kant, lådan blir 4x5
    expect(boxPorts(frame, ports, 1)[0]).toMatchObject({ cx: 3, cy: 0, outward: 0 });
    expect(boxPorts(frame, ports, 2)[0]).toMatchObject({ cx: 4, cy: 3, outward: 1 });
  });

  it('två portar på samma lådruta ger krock', () => {
    expect(portCollisions([
      { edge: 3, offset: 2, dir: 'in', item: 'metall' },
      { edge: 3, offset: 3, dir: 'in', item: 'koppar' },
    ])).toEqual(['3:2', '3:3']);
  });
});

describe('flödesmodellen', () => {
  function floorWithCopy(feedKoppar: boolean) {
    const l = motorLine();
    const { card } = measure(l.frame, l.entities, l.ports);
    const v: ModuleVersion = { frame: l.frame, entities: l.entities, ports: l.ports, card };
    const ctx: SimCtx = { getVersion: () => v };
    const g = newGrid();
    // låda 5x4 vid (2,2). Portar: V:1 -> (2,2), V:3 -> (2,3), Ö:3 -> (6,3)
    addEntity(g, makeInstance('m', 1, 2, 2, 0, l.frame));
    addEntity(g, makeSource(0, 2, E, 'metall', 'test', 0, 0, 0));
    addEntity(g, makeBelt(1, 2, E));
    if (feedKoppar) {
      addEntity(g, makeSource(0, 3, E, 'koppar', 'test', 0, 0, 0));
      addEntity(g, makeBelt(1, 3, E));
    }
    addEntity(g, makeBelt(7, 3, E));
    const sink = addEntity<SinkE>(g, makeSink(8, 3, E, 'test'));
    return { g, ctx, sink };
  }

  it('en kopia producerar enligt sitt kort', () => {
    const { g, ctx, sink } = floorWithCopy(true);
    run(g, TICKS_PER_MIN, ctx);
    const before = sink.counts.motor ?? 0;
    run(g, TICKS_PER_MIN * 2, ctx);
    const perMin = ((sink.counts.motor ?? 0) - before) / 2;
    expect(perMin).toBeGreaterThanOrEqual(11.5);
    expect(perMin).toBeLessThanOrEqual(12.5);
  });

  it('en kopia utan koppar svälter', () => {
    const { g, ctx, sink } = floorWithCopy(false);
    run(g, TICKS_PER_MIN, ctx);
    const inst = g.entities.find((e) => e.kind === 'instance')!;
    expect(sink.counts.motor ?? 0).toBe(0);
    expect(inst.kind === 'instance' && inst.flow.status).toBe('starve');
    expect(inst.kind === 'instance' && inst.flow.reason).toBe('koppar');
  });
});

describe('kretskortskedjan', () => {
  it('ugn + dragverk + montering ger 15 kretskort per minut', () => {
    const g = newGrid();
    addEntity(g, makeBelt(0, 1, E));
    addEntity(g, makeMachine('ugn', 1, 1, E)); // 1x2 vriden -> 2x1 på (1,1)-(2,1)
    addEntity(g, makeBelt(3, 1, E));
    addEntity(g, makeMachine('montering', 4, 1, E, 'kretskort'));
    addEntity(g, makeBelt(0, 3, E));
    addEntity(g, makeMachine('dragverk', 1, 3, E));
    addEntity(g, makeBelt(2, 3, E));
    addEntity(g, makeBelt(3, 3, 0));
    addEntity(g, makeBelt(3, 2, E));
    for (let x = 6; x <= 9; x++) addEntity(g, makeBelt(x, 1, E));
    const m = measure({ w: 10, h: 8 }, g.entities, [
      { edge: 3, offset: 1, dir: 'in', item: 'kisel' },
      { edge: 3, offset: 3, dir: 'in', item: 'koppar' },
      { edge: 1, offset: 1, dir: 'out', item: null },
    ]);
    const ugn = g.entities.find((e) => e.kind === 'machine' && e.mtype === 'ugn')!;
    expect([ugn.w, ugn.h]).toEqual([2, 1]);
    expect(m.card.outputs).toEqual([{ port: '1:1', item: 'kretskort', rate: 15 }]);
    expect(m.card.inputs.find((i) => i.item === 'kisel')?.rate).toBe(30);
  });
});
