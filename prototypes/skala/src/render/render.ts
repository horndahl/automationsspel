import {
  GARAGE, ITEM_INFO, MACHINES, RECIPES, WORLD_H, WORLD_W, WORLD_X0, WORLD_X1, WORLD_Y0, WORLD_Y1,
  type Item,
} from '../sim/balance';
import { boxSize } from '../sim/geometry';
import { instancePorts, machineOutputCell, tuning } from '../sim/grid';
import { getModule, getVersion, mineTicks, oreKind, oreLeft, reach, workbenchPorts, type GameState, type View } from '../sim/game';
import { DX, DY, type Dir, type Entity, type Grid, type InstanceE, type SimCtx } from '../sim/types';

export const T = 40;
export interface Camera { x: number; y: number; z: number }

export interface Ghost { x: number; y: number; w: number; h: number; ok: boolean; rot: Dir; label: string }
export interface Particle { x: number; y: number; vx: number; vy: number; life: number; color: string }

export interface RenderOpts {
  view: View; // 'floor' = världen, 'bench' = inne i arbetsbänken
  benchT: number; // 0..1 övergång in i bänken
  cam: Camera; // världskamera
  benchCam: Camera;
  hover: { x: number; y: number } | null;
  ghost: Ghost | null;
  selectedId: number | null;
  insynAll: boolean;
  insynId: number | null;
  preview(moduleId: string, version: number): Grid | null;
  rates: Record<string, number>;
  time: number; // sekunder, för animationer
  particles: Particle[];
  showReach: boolean;
}

const COL = {
  text: '#eef1f5',
  dim: '#9aa3b0',
  work: '#4fd18b',
  starve: '#ff5d5d',
  block: '#ffa940',
  idle: '#6b7380',
  accent: '#5aa9ff',
};

const statusColor = (s: string) => (s === 'work' ? COL.work : s === 'starve' ? COL.starve : s === 'block' ? COL.block : COL.idle);

function shade(hex: string, f: number) {
  const n = parseInt(hex.slice(1), 16);
  const r = Math.max(0, Math.min(255, Math.round(((n >> 16) & 255) * f)));
  const g = Math.max(0, Math.min(255, Math.round(((n >> 8) & 255) * f)));
  const b = Math.max(0, Math.min(255, Math.round((n & 255) * f)));
  return `rgb(${r},${g},${b})`;
}

function hash(x: number, y: number, k = 0) {
  let h = (x * 374761393 + y * 668265263 + k * 1442695041) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

// ---------- små ritfunktioner ----------

export function itemDot(c: CanvasRenderingContext2D, item: Item, x: number, y: number, r: number) {
  const col = ITEM_INFO[item].color;
  c.fillStyle = 'rgba(0,0,0,0.35)';
  c.beginPath(); c.arc(x + r * 0.15, y + r * 0.2, r, 0, Math.PI * 2); c.fill();
  c.fillStyle = shade(col, 0.7);
  c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill();
  c.fillStyle = col;
  c.beginPath(); c.arc(x - r * 0.12, y - r * 0.12, r * 0.78, 0, Math.PI * 2); c.fill();
  c.fillStyle = 'rgba(255,255,255,0.45)';
  c.beginPath(); c.arc(x - r * 0.35, y - r * 0.35, r * 0.25, 0, Math.PI * 2); c.fill();
  if (r >= 9) {
    c.fillStyle = '#111';
    c.font = `bold ${Math.round(r * 0.85)}px system-ui`;
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillText(ITEM_INFO[item].short, x, y + 0.5);
  }
}

function arrow(c: CanvasRenderingContext2D, cx: number, cy: number, dir: Dir, size: number, color: string) {
  c.save();
  c.translate(cx, cy);
  c.rotate((dir * Math.PI) / 2);
  c.fillStyle = color;
  c.beginPath();
  c.moveTo(0, -size);
  c.lineTo(size * 0.85, size * 0.55);
  c.lineTo(-size * 0.85, size * 0.55);
  c.closePath();
  c.fill();
  c.restore();
}

function roundRect(c: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, r: number) {
  c.beginPath();
  c.moveTo(x + r, y);
  c.arcTo(x + w, y, x + w, y + h, r);
  c.arcTo(x + w, y + h, x, y + h, r);
  c.arcTo(x, y + h, x, y, r);
  c.arcTo(x, y, x + w, y, r);
  c.closePath();
}

function label(c: CanvasRenderingContext2D, text: string, x: number, y: number, size: number, color = COL.text, bold = false) {
  c.font = `${bold ? 'bold ' : ''}${Math.max(8, Math.round(size))}px system-ui`;
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.fillStyle = 'rgba(0,0,0,0.55)';
  c.fillText(text, x + 1, y + 1);
  c.fillStyle = color;
  c.fillText(text, x, y);
}

function belt(c: CanvasRenderingContext2D, x: number, y: number, t: number, rot: Dir, time: number) {
  c.fillStyle = '#25292f';
  c.fillRect(x, y, t, t);
  c.save();
  c.translate(x + t / 2, y + t / 2);
  c.rotate((rot * Math.PI) / 2);
  // skenor
  c.fillStyle = '#5b626d';
  c.fillRect(-t / 2, -t / 2, t * 0.12, t);
  c.fillRect(t / 2 - t * 0.12, -t / 2, t * 0.12, t);
  // chevroner som rör sig i bandets riktning (uppåt i lokala koordinater)
  c.save();
  c.beginPath();
  c.rect(-t / 2 + t * 0.12, -t / 2, t * 0.76, t);
  c.clip();
  c.strokeStyle = '#3d434c';
  c.lineWidth = Math.max(1, t * 0.07);
  const off = ((time * 2) % 1) * t;
  for (let k = -1; k < 2; k++) {
    const yy = t / 2 - off - k * (t / 2);
    c.beginPath();
    c.moveTo(-t * 0.28, yy + t * 0.12);
    c.lineTo(0, yy - t * 0.06);
    c.lineTo(t * 0.28, yy + t * 0.12);
    c.stroke();
  }
  c.restore();
  c.restore();
}

// ---------- gemensam entitetsritning (värld, bänk och insyn) ----------

interface DrawOpts {
  selectedId?: number | null;
  skipPorts?: boolean;
  rates?: Record<string, number>;
  simCtx: SimCtx;
  ro?: RenderOpts;
  time: number;
  world?: boolean;
}

export function drawEntities(c: CanvasRenderingContext2D, grid: Grid, s: GameState, t: number, ox: number, oy: number, o: DrawOpts) {
  const px = (x: number) => ox + x * t;
  const py = (y: number) => oy + y * t;
  // band först, sedan varor och maskiner ovanpå
  for (const e of grid.entities) if (e.kind === 'belt') belt(c, px(e.x), py(e.y), t, e.rot, o.time);
  for (const e of grid.entities) {
    const x = px(e.x), y = py(e.y), w = e.w * t, h = e.h * t;
    switch (e.kind) {
      case 'belt':
        if (e.item) {
          const p = Math.min(e.prog, tuning.beltStep) / tuning.beltStep - 0.5;
          itemDot(c, e.item, x + w / 2 + DX[e.rot] * p * t, y + h / 2 + DY[e.rot] * p * t, t * 0.2);
        }
        break;
      case 'bridge': {
        // underliggande band i båda riktningarna, däcket ovanpå
        c.fillStyle = '#2b3038';
        c.fillRect(x, y, w, h);
        c.fillStyle = '#4a5260';
        c.fillRect(x, y + t * 0.18, w, t * 0.64);
        roundRect(c, x + t * 0.18, y - t * 0.04, w - t * 0.36, h + t * 0.08, t * 0.08);
        c.fillStyle = '#9a7b3c';
        c.fill();
        c.strokeStyle = 'rgba(0,0,0,0.45)';
        c.lineWidth = Math.max(1, t * 0.05);
        c.stroke();
        c.strokeStyle = 'rgba(255,230,160,0.35)';
        c.lineWidth = 1;
        for (let k = 1; k < 4; k++) {
          c.beginPath(); c.moveTo(x + t * 0.2, y + k * h / 4); c.lineTo(x + w - t * 0.2, y + k * h / 4); c.stroke();
        }
        for (const l of e.lanes) {
          if (!l) continue;
          const p = Math.min(l.prog, tuning.beltStep) / tuning.beltStep - 0.5;
          itemDot(c, l.item, x + w / 2 + DX[l.dir] * p * t, y + h / 2 + DY[l.dir] * p * t, t * 0.2);
        }
        break;
      }
      case 'splitter':
      case 'sorter': {
        c.fillStyle = '#25292f';
        c.fillRect(x, y, w, h);
        roundRect(c, x + t * 0.08, y + t * 0.08, w - t * 0.16, h - t * 0.16, t * 0.12);
        c.fillStyle = e.kind === 'splitter' ? '#4f6a8f' : '#7a5f9a';
        c.fill();
        c.strokeStyle = 'rgba(255,255,255,0.25)';
        c.lineWidth = 1;
        c.stroke();
        arrow(c, x + w / 2, y + h / 2, e.rot, t * 0.18, '#dfe6f0');
        if (e.kind === 'splitter') {
          arrow(c, x + w / 2 + DX[(e.rot + 3) % 4] * t * 0.28, y + h / 2 + DY[(e.rot + 3) % 4] * t * 0.28, ((e.rot + 3) % 4) as Dir, t * 0.1, '#dfe6f0');
          arrow(c, x + w / 2 + DX[(e.rot + 1) % 4] * t * 0.28, y + h / 2 + DY[(e.rot + 1) % 4] * t * 0.28, ((e.rot + 1) % 4) as Dir, t * 0.1, '#dfe6f0');
        } else itemDot(c, e.filter, x + t * 0.25, y + t * 0.25, t * 0.12);
        if (e.item) itemDot(c, e.item, x + w / 2, y + h / 2, t * 0.18);
        break;
      }
      case 'machine': drawMachine(c, e, x, y, w, h, t, o); break;
      case 'source': {
        if (o.skipPorts) break;
        const hatch = e.role === 'hatch';
        roundRect(c, x + 3, y + 3, w - 6, h - 6, t * 0.12);
        c.fillStyle = hatch ? '#3a3326' : '#2a3140';
        c.fill();
        c.strokeStyle = hatch ? '#a07a3c' : '#4a5a75';
        c.lineWidth = 2;
        c.stroke();
        itemDot(c, e.item, x + w / 2, y + h / 2 - t * 0.08, t * 0.2);
        label(c, hatch ? `${Math.floor(e.stock)}` : '∞', x + w / 2, y + h - t * 0.17, t * 0.22);
        arrow(c, x + w / 2 + DX[e.rot] * t * 0.46, y + h / 2 + DY[e.rot] * t * 0.46, e.rot, t * 0.1, COL.accent);
        if (o.rates && e.portId) {
          const r = o.rates[`${e.portId}|${e.item}`];
          if (r !== undefined) label(c, `${r.toFixed(0)}/min`, x + w / 2, y - t * 0.15, t * 0.2, COL.dim);
        }
        break;
      }
      case 'sink': {
        if (o.skipPorts) break;
        if (o.world) { drawDelivery(c, x, y, w, h, t); break; }
        roundRect(c, x + 3, y + 3, w - 6, h - 6, t * 0.12);
        c.fillStyle = e.role === 'store' ? '#3b3420' : '#33283a';
        c.fill();
        label(c, e.role === 'store' ? 'Förråd' : 'Prov', x + w / 2, y + h / 2, t * 0.2);
        if (o.rates && e.portId) {
          const parts = Object.entries(o.rates)
            .filter(([k, v]) => k.startsWith(`${e.portId}|`) && v > 0)
            .map(([k, v]) => `${ITEM_INFO[k.split('|')[1] as Item].short} ${v.toFixed(1)}`);
          if (parts.length) label(c, parts.join(' '), x + w / 2, y + h + t * 0.2, t * 0.22, COL.work);
        }
        break;
      }
      case 'drill': drawDrill(c, e, x, y, w, h, t, o.time); break;
      case 'workbench': drawWorkbench(c, s, x, y, w, h, t); break;
      case 'instance': drawContainer(c, s, e, x, y, t, o); break;
    }
  }
}

function drawMachine(c: CanvasRenderingContext2D, e: Extract<Entity, { kind: 'machine' }>, x: number, y: number, w: number, h: number, t: number, o: DrawOpts) {
  const base = { press: '#506483', dragverk: '#8a6440', ugn: '#8a3f55', smaltverk: '#7a4a3a', montering: '#3f7a64' }[e.mtype];
  c.fillStyle = 'rgba(0,0,0,0.35)';
  roundRect(c, x + 4, y + 6, w - 6, h - 6, t * 0.12); c.fill();
  const g = c.createLinearGradient(x, y, x, y + h);
  g.addColorStop(0, shade(base, 1.25));
  g.addColorStop(1, shade(base, 0.8));
  roundRect(c, x + 2, y + 2, w - 4, h - 4, t * 0.12);
  c.fillStyle = g;
  c.fill();
  c.strokeStyle = e.id === o.selectedId ? '#fff' : statusColor(e.status);
  c.lineWidth = e.id === o.selectedId ? 3 : 2;
  c.stroke();
  // detaljer
  c.fillStyle = 'rgba(255,255,255,0.08)';
  c.fillRect(x + 5, y + 5, w - 10, t * 0.14);
  if (e.mtype === 'press') {
    const k = e.prog >= 0 ? Math.abs(Math.sin(o.time * 8)) : 0;
    c.fillStyle = '#2c3442';
    c.fillRect(x + w * 0.25, y + h * 0.3 + k * h * 0.1, w * 0.5, h * 0.18);
  } else if (e.mtype === 'dragverk') {
    c.save(); c.translate(x + w / 2, y + h * 0.55); c.rotate(e.prog >= 0 ? o.time * 6 : 0);
    c.strokeStyle = '#d9a066'; c.lineWidth = 2;
    c.beginPath(); c.arc(0, 0, t * 0.16, 0, Math.PI * 1.5); c.stroke(); c.restore();
  } else if (e.mtype === 'ugn' || e.mtype === 'smaltverk') {
    const glow = e.prog >= 0 ? 0.6 + 0.3 * Math.sin(o.time * 10) : 0.15;
    c.fillStyle = `rgba(255,140,60,${glow})`;
    roundRect(c, x + w * 0.2, y + h * 0.35, w * 0.6, h * 0.35, 4); c.fill();
  }
  label(c, MACHINES[e.mtype].name, x + w / 2, y + t * 0.24, t * 0.2, COL.text, true);
  if (e.recipe) {
    const r = RECIPES[e.recipe];
    if (e.mtype === 'montering' || e.recipe !== MACHINES[e.mtype].fixedRecipe) itemDot(c, r.output, x + w / 2, y + h / 2 + t * 0.05, t * 0.22);
    if (e.prog >= 0) {
      c.fillStyle = '#0c0f13';
      c.fillRect(x + 6, y + h - 9, w - 12, 4);
      c.fillStyle = COL.work;
      c.fillRect(x + 6, y + h - 9, (w - 12) * (e.prog / (r.seconds * 20)), 4);
    }
    if (e.out > 0) label(c, `${e.out}`, x + w - t * 0.2, y + h - t * 0.32, t * 0.22);
  }
  if (e.status === 'starve' && e.missing && h > t) label(c, `väntar ${ITEM_INFO[e.missing].short}`, x + w / 2, y + h - t * 0.38, t * 0.18, COL.starve);
  const oc = machineOutputCell(e);
  arrow(c, (oc.x - e.x) * t + x + t / 2 - DX[e.rot] * t * 0.4, (oc.y - e.y) * t + y + t / 2 - DY[e.rot] * t * 0.4, e.rot, t * 0.13, '#fff');
}

function drawDrill(c: CanvasRenderingContext2D, e: Extract<Entity, { kind: 'drill' }>, x: number, y: number, w: number, h: number, t: number, time: number) {
  c.fillStyle = 'rgba(0,0,0,0.4)';
  roundRect(c, x + 5, y + 7, w - 6, h - 6, t * 0.15); c.fill();
  roundRect(c, x + 3, y + 3, w - 6, h - 6, t * 0.15);
  c.fillStyle = '#c9971f';
  c.fill();
  // varningsränder
  c.save();
  roundRect(c, x + 3, y + 3, w - 6, h - 6, t * 0.15);
  c.clip();
  c.fillStyle = '#1d1d1d';
  for (let k = -4; k < 8; k++) {
    c.beginPath();
    const sx = x + k * t * 0.35;
    c.moveTo(sx, y + 3); c.lineTo(sx + t * 0.17, y + 3); c.lineTo(sx + t * 0.17 - t * 0.2, y + t * 0.2); c.lineTo(sx - t * 0.2, y + t * 0.2);
    c.fill();
  }
  c.restore();
  // borrhuvud
  const cx = x + w / 2, cy = y + h / 2 + t * 0.08;
  c.fillStyle = '#2b2b2b';
  c.beginPath(); c.arc(cx, cy, t * 0.55, 0, Math.PI * 2); c.fill();
  c.save();
  c.translate(cx, cy);
  c.rotate(e.out < 2 && e.item ? time * 5 : 0);
  c.fillStyle = '#9aa0a8';
  for (let k = 0; k < 3; k++) {
    c.rotate((Math.PI * 2) / 3);
    c.beginPath(); c.moveTo(0, 0); c.lineTo(t * 0.45, -t * 0.12); c.lineTo(t * 0.45, t * 0.12); c.closePath(); c.fill();
  }
  c.fillStyle = '#5d636b';
  c.beginPath(); c.arc(0, 0, t * 0.14, 0, Math.PI * 2); c.fill();
  c.restore();
  if (e.item) itemDot(c, e.item, x + t * 0.35, y + h - t * 0.35, t * 0.16);
  const oc = machineOutputCell(e);
  arrow(c, (oc.x - e.x) * t + x + t / 2 - DX[e.rot] * t * 0.42, (oc.y - e.y) * t + y + t / 2 - DY[e.rot] * t * 0.42, e.rot, t * 0.15, '#fff');
}

function drawWorkbench(c: CanvasRenderingContext2D, s: GameState, x: number, y: number, w: number, h: number, t: number) {
  c.fillStyle = 'rgba(0,0,0,0.4)';
  roundRect(c, x + 6, y + 8, w - 6, h - 6, 6); c.fill();
  const g = c.createLinearGradient(x, y, x, y + h);
  g.addColorStop(0, '#9b6a3c'); g.addColorStop(1, '#6f4826');
  roundRect(c, x + 2, y + 2, w - 4, h - 4, 6);
  c.fillStyle = g; c.fill();
  c.strokeStyle = '#3e2914'; c.lineWidth = 2; c.stroke();
  // plankor
  c.strokeStyle = 'rgba(40,25,10,0.45)'; c.lineWidth = 1;
  for (let k = 1; k < 4; k++) { c.beginPath(); c.moveTo(x + 4, y + (h * k) / 4); c.lineTo(x + w - 4, y + (h * k) / 4); c.stroke(); }
  // verktyg
  c.fillStyle = '#4a4f57'; c.fillRect(x + w * 0.62, y + h * 0.12, w * 0.22, h * 0.14);
  c.fillStyle = '#b33'; c.fillRect(x + w * 0.2, y + h * 0.7, w * 0.25, h * 0.06);
  c.fillStyle = '#ddd'; c.fillRect(x + w * 0.45, y + h * 0.68, w * 0.06, h * 0.1);
  // ritning på bänken
  c.fillStyle = 'rgba(200,225,255,0.85)';
  c.fillRect(x + w * 0.3, y + h * 0.3, w * 0.4, h * 0.32);
  c.strokeStyle = '#3a6ea8'; c.lineWidth = 1;
  for (let k = 1; k < 4; k++) { c.beginPath(); c.moveTo(x + w * 0.3, y + h * 0.3 + (h * 0.32 * k) / 4); c.lineTo(x + w * 0.7, y + h * 0.3 + (h * 0.32 * k) / 4); c.stroke(); }
  label(c, s.phase === 'bench' ? 'Arbetsbänk' : 'Ritbord', x + w / 2, y - t * 0.3, t * 0.3, '#ffe2b8', true);
  label(c, 'E', x + w / 2, y + h + t * 0.3, t * 0.26, COL.dim);
  if (s.phase === 'bench') {
    for (const p of workbenchPorts(s)) {
      const ax = x + (p.cx + 0.5) * t + DX[p.outward] * t * 0.55;
      const ay = y + (p.cy + 0.5) * t + DY[p.outward] * t * 0.55;
      if (p.dir === 'in' && p.item) {
        arrow(c, ax, ay, ((p.outward + 2) % 4) as Dir, t * 0.2, ITEM_INFO[p.item].color);
      } else if (p.dir === 'out') {
        label(c, '→ Förråd', ax + t * 0.6, ay, t * 0.2, COL.dim);
      }
    }
  }
}

function drawDelivery(c: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, t: number) {
  // lastkaj med lastbil
  c.fillStyle = '#3a3a3a';
  c.fillRect(x, y, w, h);
  c.save();
  c.beginPath(); c.rect(x, y, t * 0.25, h); c.clip();
  for (let k = 0; k < h / (t * 0.3); k++) { c.fillStyle = k % 2 ? '#e0b020' : '#1c1c1c'; c.fillRect(x, y + k * t * 0.3, t * 0.25, t * 0.3); }
  c.restore();
  // lastbil
  roundRect(c, x + t * 0.45, y + t * 0.3, w + t * 1.2, h - t * 0.6, 6);
  c.fillStyle = '#d8dde4'; c.fill();
  c.strokeStyle = '#7d8590'; c.lineWidth = 2; c.stroke();
  c.fillStyle = '#2e5fa0';
  roundRect(c, x + w + t * 1.0, y + t * 0.7, t * 0.9, h - t * 1.4, 5); c.fill();
  c.save(); c.translate(x + t * 1.4, y + h / 2); c.rotate(-Math.PI / 2);
  label(c, 'NORRSKEN', 0, 0, t * 0.32, '#2e5fa0', true);
  c.restore();
  label(c, 'Lastkaj', x + w / 2, y - t * 0.3, t * 0.28, '#ffe08a', true);
}

function drawContainer(c: CanvasRenderingContext2D, s: GameState, e: InstanceE, x: number, y: number, t: number, o: DrawOpts) {
  const w = e.w * t, h = e.h * t;
  const def = getModule(s, e.moduleId);
  const v = getVersion(s, e.moduleId, e.version);
  const ro = o.ro;
  const insyn = ro && v && (ro.insynAll || ro.insynId === e.id);
  c.fillStyle = 'rgba(0,0,0,0.45)';
  roundRect(c, x + 6, y + 8, w - 6, h - 6, 5); c.fill();
  if (!insyn) {
    const g = c.createLinearGradient(x, y, x + w, y + h);
    g.addColorStop(0, '#46617f'); g.addColorStop(1, '#2c3f56');
    roundRect(c, x + 2, y + 2, w - 4, h - 4, 5);
    c.fillStyle = g; c.fill();
    // korrugering
    c.strokeStyle = 'rgba(255,255,255,0.07)'; c.lineWidth = 2;
    for (let k = x + 8; k < x + w - 6; k += Math.max(5, t * 0.22)) { c.beginPath(); c.moveTo(k, y + 6); c.lineTo(k, y + h - 6); c.stroke(); }
    // hörnbeslag
    c.fillStyle = '#1b2633';
    for (const [cx, cy] of [[x + 2, y + 2], [x + w - 10, y + 2], [x + 2, y + h - 10], [x + w - 10, y + h - 10]]) c.fillRect(cx, cy, 8, 8);
  } else if (v) {
    roundRect(c, x + 2, y + 2, w - 4, h - 4, 5);
    c.fillStyle = 'rgba(25,32,42,0.92)'; c.fill();
    const g = ro!.preview(e.moduleId, e.version);
    if (g) {
      const b = boxSize(v.frame);
      const uw = b.w * t, uh = b.h * t;
      c.save();
      c.beginPath(); c.rect(x, y, w, h); c.clip();
      c.translate(x, y);
      if (e.rot === 1) { c.translate(uh, 0); c.rotate(Math.PI / 2); }
      if (e.rot === 2) { c.translate(uw, uh); c.rotate(Math.PI); }
      if (e.rot === 3) { c.translate(0, uw); c.rotate(-Math.PI / 2); }
      drawEntities(c, g, s, t / 2, 0, 0, { skipPorts: true, simCtx: { getVersion: () => undefined }, time: o.time });
      c.restore();
    }
  }
  let edge = '#7fb2e8';
  if (e.stale) edge = COL.starve;
  else if (e.pendingVersion !== null) edge = '#ffd84a';
  roundRect(c, x + 2, y + 2, w - 4, h - 4, 5);
  c.strokeStyle = e.id === o.selectedId ? '#fff' : edge;
  c.lineWidth = e.id === o.selectedId ? 3 : 2;
  if (e.stale) c.setLineDash([6, 4]);
  c.stroke();
  c.setLineDash([]);
  if (e.flash > 0) {
    c.strokeStyle = `rgba(255,230,120,${e.flash / 40})`;
    c.lineWidth = 8;
    roundRect(c, x - 4, y - 4, w + 8, h + 8, 8); c.stroke();
  }
  const f = e.flow;
  if (!insyn) {
    // namnskylt
    const pw = Math.min(w - 12, t * 3.6);
    roundRect(c, x + w / 2 - pw / 2, y + h / 2 - t * 0.55, pw, t * 0.85, 5);
    c.fillStyle = 'rgba(10,14,20,0.78)'; c.fill();
    label(c, def?.name ?? '?', x + w / 2, y + h / 2 - t * 0.25, Math.max(11, t * 0.36), COL.text, true);
    const latest = def?.versions.length ?? 1;
    const vtxt = e.pendingVersion !== null ? `v${e.version} → v${e.pendingVersion}` : e.version < latest ? `v${e.version} (v${latest} finns)` : `v${e.version}`;
    label(c, vtxt, x + w / 2, y + h / 2 + t * 0.1, Math.max(10, t * 0.24), COL.dim);
    if (f.reason && f.status !== 'work' && f.reason !== 'startar') {
      const txt = f.reason === 'väntar på material' ? 'väntar på material'
        : f.status === 'block' ? `blockerad (${ITEM_INFO[f.reason as Item]?.short ?? ''})`
          : `svälter: ${ITEM_INFO[f.reason as Item]?.name ?? f.reason}`;
      label(c, txt, x + w / 2, y + h / 2 + t * 0.62, Math.max(11, t * 0.28), f.reason === 'väntar på material' ? '#ffd84a' : f.status === 'block' ? COL.block : COL.starve);
    }
  }
  // statuslampa
  const lamp = f.status === 'work' ? COL.work : f.status === 'block' ? COL.block : COL.starve;
  const pulse = f.status === 'work' ? 1 : 0.5 + 0.5 * Math.sin(o.time * 6);
  c.fillStyle = lamp;
  c.globalAlpha = pulse;
  c.beginPath(); c.arc(x + w - t * 0.35, y + t * 0.35, t * 0.12, 0, Math.PI * 2); c.fill();
  c.globalAlpha = 0.25 * pulse;
  c.beginPath(); c.arc(x + w - t * 0.35, y + t * 0.35, t * 0.3, 0, Math.PI * 2); c.fill();
  c.globalAlpha = 1;
  // utnyttjandemätare
  c.fillStyle = '#0c0f13';
  c.fillRect(x + 8, y + h - 11, w - 16, 4);
  c.fillStyle = f.util > 0.95 ? COL.work : f.util > 0.6 ? '#ffd84a' : COL.starve;
  c.fillRect(x + 8, y + h - 11, (w - 16) * Math.min(1, f.util), 4);
  // portar
  for (const p of instancePorts(e, o.simCtx)) {
    const cx = (p.ax - e.x) * t + x + t / 2 + DX[p.outward] * t * 0.5;
    const cy = (p.ay - e.y) * t + y + t / 2 + DY[p.outward] * t * 0.5;
    const d = (p.dir === 'in' ? (p.outward + 2) % 4 : p.outward) as Dir;
    const item = p.item ?? v?.card.outputs.find((q) => q.port === p.id)?.item;
    arrow(c, cx, cy, d, t * 0.18, item ? ITEM_INFO[item].color : '#ccc');
  }
}

// ---------- marken (förrenderad) ----------

let groundCache: HTMLCanvasElement | null = null;

/** Marken (gräs och garageplatta) för hela världen. Malmen ritas för sig, eftersom den tar slut. */
function groundCanvas(): HTMLCanvasElement {
  if (groundCache) return groundCache;
  const cv = document.createElement('canvas');
  const tt = 16;
  cv.width = WORLD_W * tt;
  cv.height = WORLD_H * tt;
  const c = cv.getContext('2d')!;
  for (let y = 0; y < WORLD_H; y++) for (let x = 0; x < WORLD_W; x++) {
    const wx = x + WORLD_X0, wy = y + WORLD_Y0;
    const n = hash(wx, wy);
    c.fillStyle = shade('#3a3f33', 0.97 + n * 0.06);
    c.fillRect(x * tt, y * tt, tt, tt);
    for (let k = 0; k < 5; k++) {
      const r = hash(wx, wy, k + 1);
      c.fillStyle = r > 0.8 ? 'rgba(220,226,232,0.08)' : r > 0.4 ? 'rgba(0,0,0,0.14)' : 'rgba(120,135,95,0.16)';
      c.fillRect(x * tt + hash(wx, wy, k + 10) * tt, y * tt + hash(wx, wy, k + 20) * tt, 1 + r * 1.5, 1 + r);
    }
  }
  // garageplatta
  const g = GARAGE;
  const gx = (g.x - WORLD_X0) * tt, gy = (g.y - WORLD_Y0) * tt;
  c.fillStyle = '#6b6e72';
  c.fillRect(gx, gy, g.w * tt, g.h * tt);
  c.strokeStyle = 'rgba(0,0,0,0.25)';
  c.lineWidth = 1;
  for (let x = 0; x <= g.w; x += 2) { c.beginPath(); c.moveTo(gx + x * tt, gy); c.lineTo(gx + x * tt, gy + g.h * tt); c.stroke(); }
  for (let y = 0; y <= g.h; y += 2) { c.beginPath(); c.moveTo(gx, gy + y * tt); c.lineTo(gx + g.w * tt, gy + y * tt); c.stroke(); }
  c.fillStyle = '#2b2d30';
  c.fillRect(gx - 3, gy - 3, g.w * tt + 6, 5); // vägg norr
  c.fillRect(gx - 3, gy - 3, 5, g.h * tt * 0.35);
  c.fillRect(gx + g.w * tt - 2, gy - 3, 5, g.h * tt * 0.35);
  c.font = 'bold 13px system-ui';
  c.fillStyle = 'rgba(255,220,120,0.35)';
  c.textAlign = 'center';
  c.fillText('GARAGE', gx + (g.w / 2) * tt, gy + (g.h - 0.8) * tt);
  groundCache = cv;
  return cv;
}

/** Malmen i de rutor som syns. Stenarna krymper när rutan töms och försvinner när den är slut. */
function drawOre(c: CanvasRenderingContext2D, s: GameState, t: number, ox: number, oy: number, W: number, H: number) {
  const x0 = Math.max(WORLD_X0, Math.floor(-ox / t) - 1), x1 = Math.min(WORLD_X1, Math.ceil((W - ox) / t) + 1);
  const y0 = Math.max(WORLD_Y0, Math.floor(-oy / t) - 1), y1 = Math.min(WORLD_Y1, Math.ceil((H - oy) / t) + 1);
  for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) {
    const it = oreKind(s, x, y);
    if (!it) continue;
    const left = oreLeft(s, x, y);
    const px = ox + x * t, py = oy + y * t;
    c.fillStyle = 'rgba(60,48,36,0.35)'; // jord under malmen, ligger kvar när den är slut
    c.beginPath(); c.arc(px + t / 2, py + t / 2, t * 0.62, 0, Math.PI * 2); c.fill();
    if (left <= 0) continue;
    const col = it === 'kol' ? '#2a2c33' : ITEM_INFO[it].color;
    const k = t / 32;
    const size = 0.6 + Math.min(1, left / 500) * 0.7;
    const stones = left > 60 ? 5 : left > 20 ? 3 : 2;
    for (let i = 0; i < stones; i++) {
      const cx = px + (4 + hash(x, y, i + 30) * 24) * k;
      const cy = py + (4 + hash(x, y, i + 40) * 24) * k;
      const r = (3 + hash(x, y, i + 50) * 5) * k * size;
      c.fillStyle = shade(col, 0.55);
      c.beginPath(); c.ellipse(cx + k, cy + 2 * k, r, r * 0.8, 0, 0, Math.PI * 2); c.fill();
      c.fillStyle = shade(col, 0.9 + hash(x, y, i) * 0.3);
      c.beginPath(); c.ellipse(cx, cy, r, r * 0.75, hash(x, y, i + 60) * 3, 0, Math.PI * 2); c.fill();
    }
  }
}

// ---------- gubben ----------

function drawPlayer(c: CanvasRenderingContext2D, s: GameState, sx: number, sy: number, tile: number, time: number) {
  const p = s.player;
  const t = tile * 1.55; // gubben är lite större än en ruta så att han syns
  const sw = p.walking ? Math.sin(p.anim * 3.2) : 0;
  c.fillStyle = 'rgba(0,0,0,0.35)';
  c.beginPath(); c.ellipse(sx + 3, sy + 6, t * 0.32, t * 0.2, 0, 0, Math.PI * 2); c.fill();
  c.save();
  c.translate(sx, sy);
  c.rotate(p.facing + Math.PI / 2); // uppåt = framåt
  // ben
  c.fillStyle = '#2a3340';
  c.fillRect(-t * 0.16, -t * 0.02 + sw * t * 0.16, t * 0.11, t * 0.26);
  c.fillRect(t * 0.05, -t * 0.02 - sw * t * 0.16, t * 0.11, t * 0.26);
  // ryggsäck
  c.fillStyle = '#5b4a2e';
  roundRect(c, -t * 0.17, t * 0.04, t * 0.34, t * 0.2, 3); c.fill();
  // kropp (overall)
  c.fillStyle = '#e8762c';
  c.beginPath(); c.ellipse(0, 0, t * 0.26, t * 0.18, 0, 0, Math.PI * 2); c.fill();
  c.fillStyle = '#f2c94c';
  c.fillRect(-t * 0.26, -t * 0.03, t * 0.52, t * 0.05); // reflexband
  // armar
  c.fillStyle = '#d1661f';
  c.beginPath(); c.ellipse(-t * 0.28, -sw * t * 0.12, t * 0.07, t * 0.12, 0, 0, Math.PI * 2); c.fill();
  c.beginPath(); c.ellipse(t * 0.28, sw * t * 0.12, t * 0.07, t * 0.12, 0, 0, Math.PI * 2); c.fill();
  // hjälm med lampa
  c.fillStyle = '#f4d03f';
  c.beginPath(); c.arc(0, -t * 0.03, t * 0.14, 0, Math.PI * 2); c.fill();
  c.fillStyle = 'rgba(255,255,255,0.5)';
  c.beginPath(); c.arc(-t * 0.04, -t * 0.08, t * 0.04, 0, Math.PI * 2); c.fill();
  c.fillStyle = '#fffbe0';
  c.beginPath(); c.arc(0, -t * 0.17, t * 0.04, 0, Math.PI * 2); c.fill();
  c.restore();
  // lampsken framåt
  const g = c.createRadialGradient(sx + Math.cos(p.facing) * t * 0.9, sy + Math.sin(p.facing) * t * 0.9, 0, sx + Math.cos(p.facing) * t * 0.9, sy + Math.sin(p.facing) * t * 0.9, t * 0.9);
  g.addColorStop(0, `rgba(255,250,210,${0.10 + 0.02 * Math.sin(time * 3)})`);
  g.addColorStop(1, 'rgba(255,250,210,0)');
  c.fillStyle = g;
  c.beginPath(); c.arc(sx + Math.cos(p.facing) * t * 0.9, sy + Math.sin(p.facing) * t * 0.9, t * 0.9, 0, Math.PI * 2); c.fill();
}

// ---------- huvudrendering ----------

export function screenToCell(cam: Camera, sx: number, sy: number) {
  return { x: Math.floor((sx - cam.x) / (T * cam.z)), y: Math.floor((sy - cam.y) / (T * cam.z)) };
}

export function render(c: CanvasRenderingContext2D, s: GameState, o: RenderOpts) {
  const W = c.canvas.width, H = c.canvas.height;
  c.fillStyle = '#15181c';
  c.fillRect(0, 0, W, H);
  const simCtx: SimCtx = { getVersion: (id, v) => getVersion(s, id, v) };

  // ---- världen
  const t = T * o.cam.z;
  const ox = o.cam.x, oy = o.cam.y;
  c.imageSmoothingEnabled = true;
  c.drawImage(groundCanvas(), ox + WORLD_X0 * t, oy + WORLD_Y0 * t, WORLD_W * t, WORLD_H * t);
  c.strokeStyle = 'rgba(0,0,0,0.6)';
  c.lineWidth = 3;
  c.strokeRect(ox + WORLD_X0 * t, oy + WORLD_Y0 * t, WORLD_W * t, WORLD_H * t);
  drawOre(c, s, t, ox, oy, W, H);
  drawEntities(c, s.floor, s, t, ox, oy, { selectedId: o.view === 'floor' ? o.selectedId : null, simCtx, ro: o, time: o.time, world: true });

  // brytning
  if (s.mining) {
    const m = s.mining;
    const cx = ox + (m.x + 0.5) * t, cy = oy + (m.y + 0.5) * t;
    c.strokeStyle = '#fff';
    c.lineWidth = 3;
    c.beginPath(); c.arc(cx, cy, t * 0.42, -Math.PI / 2, -Math.PI / 2 + (Math.PI * 2 * m.prog) / mineTicks(s)); c.stroke();
  }
  // partiklar
  for (const p of o.particles) {
    c.globalAlpha = Math.max(0, p.life);
    c.fillStyle = p.color;
    c.fillRect(ox + p.x * t - 2, oy + p.y * t - 2, 4, 4);
  }
  c.globalAlpha = 1;
  drawPlayer(c, s, ox + s.player.x * t, oy + s.player.y * t, t, o.time);
  if (o.showReach && o.view === 'floor') {
    c.strokeStyle = 'rgba(90,169,255,0.18)';
    c.setLineDash([6, 6]);
    c.lineWidth = 2;
    c.beginPath(); c.arc(ox + s.player.x * t, oy + s.player.y * t, reach(s) * t, 0, Math.PI * 2); c.stroke();
    c.setLineDash([]);
  }
  if (o.view === 'floor') drawGhostAndHover(c, o, t, ox, oy);

  // ---- inne i bänken
  if (o.benchT > 0) {
    const k = o.benchT;
    c.fillStyle = `rgba(10,12,16,${0.82 * k})`;
    c.fillRect(0, 0, W, H);
    const bc = o.benchCam;
    const bt = T * bc.z * (0.6 + 0.4 * k);
    const fw = s.bench.frame.w, fh = s.bench.frame.h;
    const cx = bc.x + (fw / 2) * T * bc.z, cy = bc.y + (fh / 2) * T * bc.z;
    const bx = cx - (fw / 2) * bt, by = cy - (fh / 2) * bt;
    c.globalAlpha = k;
    // bänkskivan
    const g = c.createLinearGradient(bx, by, bx, by + 10 * bt);
    g.addColorStop(0, '#7a5232'); g.addColorStop(1, '#5a3b22');
    roundRect(c, bx - bt * 1.4, by - bt * 1.4, (10 + 2.8) * bt, (8 + 2.8) * bt, 14);
    c.fillStyle = g; c.fill();
    c.strokeStyle = 'rgba(30,18,8,0.5)'; c.lineWidth = 1;
    for (let k2 = 1; k2 < 10; k2++) { c.beginPath(); c.moveTo(bx - bt * 1.4, by - bt * 1.4 + k2 * bt * 1.1); c.lineTo(bx + (10 + 1.4) * bt, by - bt * 1.4 + k2 * bt * 1.1); c.stroke(); }
    c.fillStyle = 'rgba(28,34,44,0.96)';
    c.fillRect(bx, by, fw * bt, fh * bt);
    c.strokeStyle = 'rgba(255,255,255,0.05)';
    c.beginPath();
    for (let x = 0; x <= fw; x++) { c.moveTo(bx + x * bt, by); c.lineTo(bx + x * bt, by + fh * bt); }
    for (let y = 0; y <= fh; y++) { c.moveTo(bx, by + y * bt); c.lineTo(bx + fw * bt, by + y * bt); }
    c.stroke();
    c.strokeStyle = COL.accent;
    c.lineWidth = 2;
    c.strokeRect(bx, by, fw * bt, fh * bt);
    const b = boxSize(s.bench.frame);
    const title = s.phase === 'bench' ? 'Arbetsbänken – det du bygger här levereras till Förrådet' : `Ritbordet · ram ${fw}×${fh} → container ${b.w}×${b.h} i världen`;
    label(c, title, bx + (fw * bt) / 2, by - bt * 0.9, Math.max(12, bt * 0.32), '#ffe2b8', true);
    drawEntities(c, s.bench.grid, s, bt, bx, by, { selectedId: o.view === 'bench' ? o.selectedId : null, rates: o.rates, simCtx, time: o.time });
    c.globalAlpha = 1;
    if (o.view === 'bench' && k >= 1) drawGhostAndHover(c, o, bt, bx, by);
  }
}

function drawGhostAndHover(c: CanvasRenderingContext2D, o: RenderOpts, t: number, ox: number, oy: number) {
  if (o.ghost) {
    const g = o.ghost;
    c.fillStyle = g.ok ? 'rgba(90,169,255,0.25)' : 'rgba(255,93,93,0.25)';
    c.fillRect(ox + g.x * t, oy + g.y * t, g.w * t, g.h * t);
    c.strokeStyle = g.ok ? '#5aa9ff' : '#ff5d5d';
    c.lineWidth = 2;
    c.strokeRect(ox + g.x * t, oy + g.y * t, g.w * t, g.h * t);
    arrow(c, ox + (g.x + g.w / 2) * t, oy + (g.y + g.h / 2) * t, g.rot, t * 0.22, '#fff');
    if (g.label) label(c, g.label, ox + (g.x + g.w / 2) * t, oy + g.y * t - t * 0.3, t * 0.26);
  } else if (o.hover) {
    c.strokeStyle = 'rgba(255,255,255,0.45)';
    c.lineWidth = 1;
    c.strokeRect(ox + o.hover.x * t, oy + o.hover.y * t, t, t);
  }
}

export type { Entity };
