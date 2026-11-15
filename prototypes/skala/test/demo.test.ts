import { describe, expect, it } from 'vitest';
import { buildDemo } from '../src/demo';
import type { InstanceE } from '../src/sim/types';

describe('demovärlden', () => {
  it('borrar matar containern och motorer når lastkajen', () => {
    const d = buildDemo('golv')!;
    const s = d.state;
    const drills = s.floor.entities.filter((e) => e.kind === 'drill');
    expect(drills).toHaveLength(2);
    const copies = s.floor.entities.filter((e): e is InstanceE => e.kind === 'instance');
    expect(copies).toHaveLength(2);
    expect(copies[0].flow.util).toBeGreaterThan(0.8);
    expect(copies[1].flow.status).toBe('starve');
    const delivered = s.floor.entities.find((e) => e.kind === 'sink');
    expect(delivered?.kind === 'sink' && (delivered.counts.motor ?? 0)).toBeGreaterThan(10);
  });

  it('förhandsvisningen i försegla-demot visar dubblad takt', () => {
    const d = buildDemo('forsegla')!;
    expect(d.preview?.rates[0]).toMatchObject({ item: 'motor', before: 12, after: 24 });
  });

  it('startdemot är ett nytt spel med gubben i garaget', () => {
    const d = buildDemo('start')!;
    expect(d.state.phase).toBe('bench');
    expect(d.state.player.x).toBeGreaterThan(6);
  });
});
