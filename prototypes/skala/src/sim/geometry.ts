import type { Dir, PortDef } from './types';
import { portId } from './types';

/** Lådans storlek på golvet: ramens mått delat med två, avrundat uppåt. */
export function boxSize(frame: { w: number; h: number }) {
  return { w: Math.ceil(frame.w / 2), h: Math.ceil(frame.h / 2) };
}

export function rotatedSize(w: number, h: number, rot: Dir) {
  return rot % 2 === 0 ? { w, h } : { w: h, h: w };
}

export interface BoxPort {
  id: string;
  dir: 'in' | 'out';
  item: PortDef['item'];
  cx: number; // cell inom lådan (efter rotation)
  cy: number;
  outward: Dir; // riktning ut ur lådan
}

/** Var portarna hamnar på lådan, givet ramens portar och lådans rotation. */
export function boxPorts(frame: { w: number; h: number }, ports: PortDef[], rot: Dir): BoxPort[] {
  const b = boxSize(frame);
  return ports.map((p) => {
    const o = Math.floor(p.offset / 2);
    let x: number, y: number;
    switch (p.edge) {
      case 0: x = o; y = 0; break;
      case 1: x = b.w - 1; y = o; break;
      case 2: x = o; y = b.h - 1; break;
      default: x = 0; y = o; break;
    }
    let W = b.w, H = b.h;
    let d = p.edge as number;
    for (let i = 0; i < rot; i++) {
      const nx = H - 1 - y;
      const ny = x;
      x = nx; y = ny;
      const t = W; W = H; H = t;
      d = (d + 1) % 4;
    }
    return { id: portId(p), dir: p.dir, item: p.item, cx: x, cy: y, outward: d as Dir };
  });
}

/** Portar som skulle hamna på samma ruta och sida på lådan. */
export function portCollisions(ports: PortDef[]): string[] {
  const seen = new Map<string, string>();
  const bad: string[] = [];
  for (const p of ports) {
    const key = `${p.edge}:${Math.floor(p.offset / 2)}`;
    const prev = seen.get(key);
    if (prev) bad.push(prev, portId(p));
    else seen.set(key, portId(p));
  }
  return bad;
}

/** Portens ruta på bänken (utanför ramen) och riktningen ut ur ramen. */
export function benchPortCell(p: { edge: Dir; offset: number }, frame: { w: number; h: number }) {
  switch (p.edge) {
    case 0: return { x: p.offset, y: -1 };
    case 1: return { x: frame.w, y: p.offset };
    case 2: return { x: p.offset, y: frame.h };
    default: return { x: -1, y: p.offset };
  }
}

export function edgeLength(edge: Dir, frame: { w: number; h: number }) {
  return edge % 2 === 0 ? frame.w : frame.h;
}
