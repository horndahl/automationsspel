import { addEntity, makeBelt, makeMachine, newGrid } from '../src/sim/grid';
import type { Dir, Entity, PortDef } from '../src/sim/types';

/** En motorlinje på bänken: en press, ett dragverk och en montering. */
export function motorLine(extraDragverk = false) {
  const g = newGrid();
  const E: Dir = 1, S: Dir = 2, N: Dir = 0;
  // metall: port V:1 -> (0,1) -> press (1,1) -> (2,1),(3,1) -> montering (4,1)
  addEntity(g, makeBelt(0, 1, E));
  addEntity(g, makeMachine('press', 1, 1, E));
  addEntity(g, makeBelt(2, 1, E));
  addEntity(g, makeBelt(3, 1, E));
  addEntity(g, makeMachine('montering', 4, 1, E, 'motor'));
  // koppar: port V:3 -> (0,3) -> dragverk (1,3) -> (2,3) -> (3,3) N -> (3,2) E -> montering
  addEntity(g, makeBelt(0, 3, E));
  addEntity(g, makeMachine('dragverk', 1, 3, E));
  addEntity(g, makeBelt(2, 3, E));
  addEntity(g, makeBelt(3, 3, N));
  addEntity(g, makeBelt(3, 2, E));
  if (extraDragverk) {
    // koppar 2: port V:5 -> (0,5) -> dragverk (1,5) -> (2,5) -> (3,5) N -> (3,4) N -> (3,3)
    addEntity(g, makeBelt(0, 5, E));
    addEntity(g, makeMachine('dragverk', 1, 5, E));
    addEntity(g, makeBelt(2, 5, E));
    addEntity(g, makeBelt(3, 5, N));
    addEntity(g, makeBelt(3, 4, N));
  }
  // ut: montering -> (6,1) .. (8,1) -> (9,1) S -> (9,2) S -> (9,3) E -> port Ö:3
  addEntity(g, makeBelt(6, 1, E));
  addEntity(g, makeBelt(7, 1, E));
  addEntity(g, makeBelt(8, 1, E));
  addEntity(g, makeBelt(9, 1, S));
  addEntity(g, makeBelt(9, 2, S));
  addEntity(g, makeBelt(9, 3, E));
  const ports: PortDef[] = [
    { edge: 3, offset: 1, dir: 'in', item: 'metall' },
    { edge: 3, offset: 3, dir: 'in', item: 'koppar' },
    { edge: 1, offset: 3, dir: 'out', item: null },
  ];
  if (extraDragverk) ports.push({ edge: 3, offset: 5, dir: 'in', item: 'koppar' });
  return { frame: { w: 10, h: 8 }, entities: g.entities as Entity[], ports };
}
