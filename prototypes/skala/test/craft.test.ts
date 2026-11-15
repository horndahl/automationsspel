import { describe, expect, it } from 'vitest';
import { newGame, queueCraft, tick } from '../src/sim/game';

describe('handförädling', () => {
  it('gör plåt och tråd av malm i ryggsäcken och räknas inte till beställningen', () => {
    const s = newGame();
    s.store = { metall: 3, koppar: 2 };
    expect(queueCraft(s, 'plat')).toBeNull();
    expect(queueCraft(s, 'plat')).not.toBeNull(); // all metall är redan i kön
    queueCraft(s, 'trad');
    const oc = s.orderCount;
    for (let i = 0; i < 40 * 5 + 5; i++) tick(s);
    expect(s.store).toMatchObject({ plat: 3, metall: 0, trad: 4, koppar: 0 });
    expect(s.orderCount).toBe(oc);
  });
});
