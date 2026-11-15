import {
  DELIVERY, GARAGE, ITEM_INFO, ITEMS, LOGISTICS_COST, MACHINES, ORDERS, RAW, RECIPES, RESEARCH, SIDE_ORDERS, TICKS_PER_MIN, WORLD_H, WORLD_W, WORLD_X0, WORLD_Y0,
  recipeName, researchDef,
  type Item, type RecipeId,
} from './sim/balance';
import { boxSize, rotatedSize } from './sim/geometry';
import {
  applyReseal, benchHasContent, benchRates, build, costLabel, deserialize, exportLog, flowRate,
  getModule, getVersion, hasUnlock, inBounds, inReach, loadHatch, logEvent, logResealCancel, movePlayer,
  nearWorkbench, newDesign, newGame, openModule, oreAt, placePort, remove, renameModule, retryUpgrade, seal,
  serialize, setFrame, setMining, queueCraft, HAND_RECIPES, currentSideOrder, oreKind, oreLeft, researchOpen, researchProgress, researchState, startResearch, stopResearch, setRecipe, setRot, setSorterFilter, tick, toolUnlocked,
  type GameState, type HandRecipe, type ResealPreview, type Tool, type View,
} from './sim/game';
import { entityAt, isFree, tickGrid, tuning } from './sim/grid';
import { buildTestGrid, type Cost } from './sim/module';
import type { Dir, Entity, Grid, InstanceE } from './sim/types';
import { DX, DY } from './sim/types';
import { render, screenToCell, T, type Camera, type Ghost, type Particle } from './render/render';
import { buildDemo } from './demo';

const SAVE_KEY = 'skala-save-v2';

// ---------- tillstånd ----------

function load(): GameState | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    return raw ? deserialize(raw) : null;
  } catch {
    return null;
  }
}
function save() {
  if (demo) return; // demolägen sparas aldrig
  try { localStorage.setItem(SAVE_KEY, serialize(s)); } catch { /* full eller blockerad lagring */ }
}

const demoName = new URLSearchParams(location.search).get('demo');
const demo = demoName ? buildDemo(demoName) : null;
let s: GameState = demo?.state ?? load() ?? newGame();
logEvent(s, 'session_start', { ordersDone: s.orderIdx });

const ui = {
  view: (demo?.view ?? 'floor') as View, // 'floor' = världen, 'bench' = inne i bänken
  benchT: demo?.view === 'bench' ? 1 : 0,
  tool: { kind: 'select' } as Tool,
  rot: 1 as Dir,
  zoom: demo?.zoom ?? 1.25,
  cam: { x: 0, y: 0, z: 1.25 } as Camera,
  camInit: false,
  hover: null as { x: number; y: number } | null,
  mouse: { x: 0, y: 0 },
  mouseDown: false,
  keys: new Set<string>(),
  selected: null as { view: View; id: number } | null,
  speed: 1,
  insynId: null as number | null,
  insynZoomLogged: false,
  preview: (demo?.preview ?? null) as ResealPreview | null,
  recipe: 'motor' as RecipeId,
  filter: 'metall' as Item,
  inportItem: 'metall' as Item,
  drag: null as null | { kind: 'build' | 'remove'; last: { x: number; y: number } },
  errors: [] as { text: string; until: number }[],
  particles: [] as Particle[],
  lastMineCount: 0,
  time: 0,
};

const canvas = document.getElementById('c') as HTMLCanvasElement;
const c2d = canvas.getContext('2d')!;
const $ = (id: string) => document.getElementById(id)!;

function resize() {
  canvas.width = window.innerWidth;
  canvas.height = window.innerHeight;
}
window.addEventListener('resize', resize);
resize();

function benchCam(): Camera {
  const area = { x: 20, y: 70, w: window.innerWidth - 360, h: window.innerHeight - 200 };
  const world = { x: -1.6, y: -1.6, w: 13.2, h: 11.2 };
  const z = Math.max(0.5, Math.min(2.2, area.w / (world.w * T), area.h / (world.h * T)));
  return {
    z,
    x: area.x + (area.w - world.w * T * z) / 2 - world.x * T * z,
    y: area.y + (area.h - world.h * T * z) / 2 - world.y * T * z,
  };
}

function updateWorldCam(dt: number) {
  const z = ui.zoom;
  const W = window.innerWidth - 330, H = window.innerHeight - 90;
  const tx = W / 2 + 10 - s.player.x * T * z;
  const ty = H / 2 + 45 - s.player.y * T * z;
  if (!ui.camInit || demo) { ui.cam = { x: tx, y: ty, z }; ui.camInit = true; }
  const k = Math.min(1, dt * 8);
  ui.cam.x += (tx - ui.cam.x) * k;
  ui.cam.y += (ty - ui.cam.y) * k;
  ui.cam.z = z;
  if (demo?.focus) {
    ui.cam.x = W / 2 + 10 - demo.focus[0] * T * z;
    ui.cam.y = H / 2 + 45 - demo.focus[1] * T * z;
  }
}

const activeCam = () => (ui.view === 'bench' ? benchCam() : ui.cam);

function err(text: string | null) {
  if (!text) return;
  const same = ui.errors.find((e) => e.text === text);
  if (same) { same.until = performance.now() + 3000; return; }
  ui.errors.push({ text, until: performance.now() + 3000 });
  if (ui.errors.length > 3) ui.errors.shift();
}

// ---------- insyn ----------

const previews = new Map<string, Grid>();
const previewsUsed = new Set<string>();
function previewGrid(moduleId: string, version: number): Grid | null {
  const k = `${moduleId}@${version}`;
  previewsUsed.add(k);
  let g = previews.get(k);
  if (!g) {
    const v = getVersion(s, moduleId, version);
    if (!v) return null;
    g = buildTestGrid(v.frame, v.entities, v.ports);
    for (let i = 0; i < 600; i++) tickGrid(g, { getVersion: () => undefined });
    previews.set(k, g);
  }
  return g;
}
const insynAll = () => ui.view === 'floor' && ui.zoom >= 2.2;

// ---------- bänken ----------

/** I bänkfasen måste gubben stå vid bänken. Efter förseglingen kan ritbordet öppnas var som helst. */
function openBench(anywhere = false) {
  if (!anywhere && !nearWorkbench(s)) { err('Gå fram till arbetsbänken i garaget först.'); return; }
  ui.view = 'bench';
  ui.selected = null;
  if (ui.tool.kind === 'copy' || ui.tool.kind === 'drill') setTool({ kind: 'select' });
  setMining(s, null);
}
function closeBench() {
  ui.view = 'floor';
  ui.selected = null;
  if (ui.tool.kind === 'machine' || ui.tool.kind === 'inport' || ui.tool.kind === 'outport') setTool({ kind: 'select' });
}

// ---------- palett ----------

interface PaletteEntry { label: string; tool: Tool; cost: string }

function palette(): PaletteEntry[] {
  const out: PaletteEntry[] = [
    { label: ui.view === 'floor' ? 'Välj / bryt' : 'Välj', tool: { kind: 'select' }, cost: '' },
    { label: 'Riv', tool: { kind: 'remove' }, cost: '' },
    { label: 'Rullband', tool: { kind: 'belt' }, cost: costLabel(LOGISTICS_COST.belt) },
    { label: 'Bandbro', tool: { kind: 'bridge' }, cost: costLabel(LOGISTICS_COST.bridge) },
    { label: 'Delare', tool: { kind: 'splitter' }, cost: costLabel(LOGISTICS_COST.splitter) },
    { label: 'Sorterare', tool: { kind: 'sorter', filter: ui.filter }, cost: costLabel(LOGISTICS_COST.sorter) },
  ];
  if (ui.view === 'floor') {
    out.push({ label: 'Borr', tool: { kind: 'drill' }, cost: costLabel(LOGISTICS_COST.drill) });
  } else {
    out.push(
      { label: 'Press', tool: { kind: 'machine', mtype: 'press' }, cost: costLabel(MACHINES.press.cost) },
      { label: 'Dragverk', tool: { kind: 'machine', mtype: 'dragverk' }, cost: costLabel(MACHINES.dragverk.cost) },
      { label: 'Ugn', tool: { kind: 'machine', mtype: 'ugn' }, cost: costLabel(MACHINES.ugn.cost) },
      { label: 'Montering', tool: { kind: 'machine', mtype: 'montering', recipe: ui.recipe }, cost: costLabel(MACHINES.montering.cost) },
    );
    if (hasUnlock(s, 'smaltverk')) out.push({ label: 'Smältverk', tool: { kind: 'machine', mtype: 'smaltverk' }, cost: costLabel(MACHINES.smaltverk.cost) });
    if (s.phase === 'floor') {
      out.push(
        { label: 'Inport', tool: { kind: 'inport', item: ui.inportItem }, cost: '' },
        { label: 'Utport', tool: { kind: 'outport' }, cost: '' },
      );
    }
  }
  return out;
}

function sameTool(a: Tool, b: Tool) {
  if (a.kind !== b.kind) return false;
  if (a.kind === 'machine' && b.kind === 'machine') return a.mtype === b.mtype;
  if (a.kind === 'copy' && b.kind === 'copy') return a.moduleId === b.moduleId;
  return true;
}
function setTool(t: Tool) { ui.tool = t; }

// ---------- spelets handlingar ----------

function gridOf(view: View) { return view === 'bench' ? s.bench.grid : s.floor; }

function doSeal() {
  const r = seal(s);
  if (r.error) return err(r.error);
  if (r.preview) { ui.preview = r.preview; return; }
  if (r.removedPorts?.length) err(`Oanvända portar togs bort (${r.removedPorts.length}).`);
  previews.clear();
  closeBench();
  setTool({ kind: 'copy', moduleId: r.moduleId! });
  ui.rot = 0;
  err(`${getModule(s, r.moduleId!)?.name} är förseglad. Ställ ut containern i världen (R vrider).`);
}

function resealChoice(choice: 'update' | 'fork' | 'cancel') {
  const pv = ui.preview;
  ui.preview = null;
  if (!pv) return;
  if (choice === 'cancel') { logResealCancel(s, pv); return; }
  const id = applyReseal(s, pv, choice);
  previews.clear();
  closeBench();
  if (choice === 'fork') {
    err(`Sparad som ny modul: ${getModule(s, id)?.name}.`);
    setTool({ kind: 'copy', moduleId: id });
  } else setTool({ kind: 'select' });
}

function exportJson() {
  const data = exportLog(s);
  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `skala-logg-${new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-')}.json`;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

// ---------- mus ----------

canvas.addEventListener('contextmenu', (e) => e.preventDefault());

function cellAt(sx: number, sy: number) { return screenToCell(activeCam(), sx, sy); }

canvas.addEventListener('mousedown', (e) => {
  if (ui.preview) return;
  const cell = cellAt(e.offsetX, e.offsetY);
  if (e.button === 2) { // högerklick river
    err(remove(s, ui.view, cell.x, cell.y));
    ui.drag = { kind: 'remove', last: cell };
    return;
  }
  if (e.button !== 0) return;
  ui.mouseDown = true;
  const t = ui.tool;
  switch (t.kind) {
    case 'select': {
      if (ui.view === 'bench' && loadHatch(s, cell.x, cell.y)) return;
      if (ui.view === 'floor') {
        const ent = entityAt(s.floor, cell.x, cell.y);
        if (ent?.kind === 'workbench') { openBench(s.phase === 'floor'); return; }
        if (!ent && oreAt(s, cell.x, cell.y)) { err(setMining(s, cell)); return; }
      }
      const ent = entityAt(gridOf(ui.view), cell.x, cell.y);
      ui.selected = ent ? { view: ui.view, id: ent.id } : null;
      if (!ent) ui.insynId = null;
      return;
    }
    case 'remove':
      err(remove(s, ui.view, cell.x, cell.y));
      ui.drag = { kind: 'remove', last: cell };
      return;
    case 'inport':
      if (ui.view === 'bench') err(placePort(s, cell.x, cell.y, 'in', t.item));
      return;
    case 'outport':
      if (ui.view === 'bench') err(placePort(s, cell.x, cell.y, 'out', null));
      return;
    case 'belt': {
      const ex = entityAt(gridOf(ui.view), cell.x, cell.y);
      if (ex?.kind === 'belt') setRot(s, ui.view, cell.x, cell.y, ui.rot);
      else if (ex?.kind !== 'bridge') err(build(s, ui.view, t, cell.x, cell.y, ui.rot));
      ui.drag = { kind: 'build', last: cell };
      return;
    }
    default:
      err(build(s, ui.view, t, cell.x, cell.y, ui.rot));
  }
});

function dirBetween(a: { x: number; y: number }, b: { x: number; y: number }): Dir {
  if (b.x > a.x) return 1;
  if (b.x < a.x) return 3;
  if (b.y > a.y) return 2;
  return 0;
}

window.addEventListener('mousemove', (e) => {
  ui.mouse = { x: e.clientX, y: e.clientY };
  const cell = cellAt(e.clientX, e.clientY);
  ui.hover = cell;
  const d = ui.drag;
  if (!d) return;
  while (d.last.x !== cell.x || d.last.y !== cell.y) {
    const next = { ...d.last };
    if (next.x !== cell.x) next.x += Math.sign(cell.x - next.x);
    else next.y += Math.sign(cell.y - next.y);
    if (d.kind === 'remove') {
      remove(s, ui.view, next.x, next.y);
    } else {
      const dir = dirBetween(d.last, next);
      setRot(s, ui.view, d.last.x, d.last.y, dir);
      const g = gridOf(ui.view);
      const ex = entityAt(g, next.x, next.y);
      // Tvärs över ett band mitt i en linje: lägg en bandbro i stället för att vrida bandet.
      const midLine = ex?.kind === 'belt' && ex.rot % 2 !== dir % 2
        && entityAt(g, ex.x - DX[ex.rot], ex.y - DY[ex.rot]) !== undefined;
      if (midLine && toolUnlocked(s, { kind: 'bridge' })) {
        const m = build(s, ui.view, { kind: 'bridge' }, next.x, next.y, dir);
        if (m) { err(m); ui.drag = null; return; }
      } else if (ex?.kind === 'belt') setRot(s, ui.view, next.x, next.y, dir);
      else if (!ex) {
        const inside = ui.view === 'floor' || inBounds(s, 'bench', next.x, next.y, 1, 1);
        const m = inside ? build(s, ui.view, { kind: 'belt' }, next.x, next.y, dir) : null;
        if (m) { err(m); ui.drag = null; return; }
      }
      ui.rot = dir;
    }
    d.last = next;
  }
});

window.addEventListener('mouseup', () => {
  ui.drag = null;
  ui.mouseDown = false;
  setMining(s, null);
});

canvas.addEventListener('wheel', (e) => {
  e.preventDefault();
  if (ui.view !== 'floor') return;
  ui.zoom = Math.max(0.5, Math.min(3.2, ui.zoom * (e.deltaY < 0 ? 1.12 : 1 / 1.12)));
}, { passive: false });

// ---------- tangentbord ----------

const MOVE_KEYS = new Set(['w', 'a', 's', 'd', 'arrowup', 'arrowdown', 'arrowleft', 'arrowright']);

window.addEventListener('keydown', (e) => {
  if ((e.target as HTMLElement).tagName === 'INPUT') return;
  const k = e.key.toLowerCase();
  if (ui.preview) {
    if (k === 'escape') resealChoice('cancel');
    return;
  }
  if (MOVE_KEYS.has(k)) { ui.keys.add(k); e.preventDefault(); return; }
  if ((k >= '1' && k <= '9') || k === '0') {
    const p = palette()[k === '0' ? 9 : Number(k) - 1];
    if (p && toolUnlocked(s, p.tool)) setTool(p.tool);
  } else if (k === 'r') {
    ui.rot = ((ui.rot + (e.shiftKey ? 3 : 1)) % 4) as Dir;
  } else if (k === 'x') {
    setTool({ kind: 'remove' });
  } else if (k === 'e') {
    if (ui.view === 'bench') closeBench(); else openBench();
  } else if (k === 'tab') {
    e.preventDefault();
    if (ui.view === 'bench') closeBench();
    else openBench(s.phase === 'floor');
  } else if (k === 'escape') {
    if (overlay) toggleOverlay(overlay);
    else if (ui.tool.kind !== 'select') setTool({ kind: 'select' });
    else if (ui.view === 'bench') closeBench();
    ui.insynId = null;
    ui.selected = null;
  } else if (k === 'f') {
    toggleOverlay('research');
  } else if (k === 'm') {
    toggleOverlay('map');
  } else if (k === ' ') {
    e.preventDefault();
    ui.speed = ui.speed === 0 ? 1 : 0;
  } else if (k === 'i' && ui.view === 'floor' && ui.hover) {
    const ent = entityAt(s.floor, ui.hover.x, ui.hover.y);
    if (ent?.kind === 'instance') toggleInsyn(ent.id);
  }
});
window.addEventListener('keyup', (e) => { ui.keys.delete(e.key.toLowerCase()); });
window.addEventListener('blur', () => ui.keys.clear());

function toggleInsyn(id: number) {
  ui.insynId = ui.insynId === id ? null : id;
  if (ui.insynId) logEvent(s, 'insyn', { mode: 'box' });
}

// ---------- paneler ----------

const lastHtml = new Map<string, string>();
function setHTML(id: string, html: string) {
  if (lastHtml.get(id) === html) return;
  lastHtml.set(id, html);
  $(id).innerHTML = html;
}

const itemName = (it: Item) => ITEM_INFO[it].name;
const dot = (it: Item) => `<span class="dot" style="background:${ITEM_INFO[it].color}"></span>`;
const fmt = (n: number) => (Math.round(n * 10) / 10).toString().replace('.', ',');
const costHtml = (c: Cost) => (Object.entries(c) as [Item, number][]).filter(([, n]) => n).map(([it, n]) => `${dot(it)}${n} ${itemName(it).toLowerCase()}`).join(', ') || '–';
const flows = (f: { item: Item; rate: number }[]) => f.map((x) => `${dot(x.item)}${fmt(x.rate)} ${itemName(x.item).toLowerCase()}`).join(', ') || '–';

function itemSelect(act: string, value: Item, items: Item[]) {
  return `<select data-change="${act}">${items.map((it) => `<option value="${it}" ${it === value ? 'selected' : ''}>${itemName(it)}</option>`).join('')}</select>`;
}

function renderTop() {
  const storeItems = (Object.entries(s.store) as [Item, number][]).filter(([, n]) => n >= 1);
  const min = Math.floor(s.playMs / 60000);
  setHTML('top', `
    <b>Skala</b><span class="muted">v0.2</span>${demo ? '<span class="warn">DEMO – sparas inte</span>' : ''}
    <button data-act="bench" class="${ui.view === 'bench' ? 'on' : ''}">${ui.view === 'bench' ? 'Lämna bänken (E)' : s.phase === 'bench' ? 'Arbetsbänken (E)' : 'Ritbordet (Tab)'}</button>
    <span class="sep"></span>
    ${[0, 1, 2, 4].map((v) => `<button data-act="speed:${v}" class="${ui.speed === v ? 'on' : ''}">${v === 0 ? '❚❚' : `×${v}`}</button>`).join('')}
    <span class="sep"></span>
    <span class="muted">Ryggsäck</span>
    <span class="store">${storeItems.length ? storeItems.map(([it, n]) => `<span class="slot" title="${itemName(it)}">${dot(it)}<span class="muted">${ITEM_INFO[it].short}</span> <b>${Math.floor(n)}</b></span>`).join('') : '<span class="muted">tom</span>'}</span>
    <button data-act="craft:plat" title="Gör 5 plåt av 5 metall ur ryggsäcken, för hand (2 s styck)">Pressa plåt</button>
    <button data-act="craft:trad" title="Gör 10 tråd av 5 koppar ur ryggsäcken, för hand (2 s per 2 tråd)">Dra tråd</button>
    ${HAND_RECIPES.filter((k) => (s.craft?.[k] ?? 0) > 0).map((k) => `<span class="muted">för hand: ${(s.craft![k] ?? 0) * RECIPES[k].count} ${itemName(k).toLowerCase()}</span>`).join(' ')}
    <span class="spacer"></span>
    <span class="muted">${min} min</span>
    <button data-act="research" title="F">Forskning</button>
    <button data-act="map" title="M">Karta</button>
    <button data-act="help">?</button>
    <button data-act="export">Exportera logg</button>
    <button data-act="reset">Nytt spel</button>
  `);
}

function renderToolbar() {
  const pal = palette();
  const recipes = (MACHINES.montering.recipes ?? []).filter((r) => hasUnlock(s, `recipe:${r}`));
  const buttons = pal.map((p, i) => {
    const unlocked = toolUnlocked(s, p.tool);
    const active = sameTool(ui.tool, p.tool);
    return `<button class="tb ${active ? 'on' : ''}" data-act="tool:${i}" ${unlocked ? '' : 'disabled'}>
      <span class="key">${i === 9 ? 0 : i + 1}</span><span class="name">${p.label}</span><span class="cost">${unlocked ? p.cost || '&nbsp;' : 'låst'}</span></button>`;
  }).join('');
  let extra = '';
  const t = ui.tool;
  if (t.kind === 'machine' && t.mtype === 'montering') extra = `Recept: <select data-change="recipe">${recipes.map((r) => `<option value="${r}" ${r === ui.recipe ? 'selected' : ''}>${recipeName(r)}</option>`).join('')}</select>`;
  if (t.kind === 'sorter') extra = `Filter: ${itemSelect('filter', ui.filter, ITEMS)}`;
  if (t.kind === 'inport') extra = `Vara: ${itemSelect('inport-item', ui.inportItem, ITEMS)}`;
  if (t.kind === 'copy') extra = `Ställer ut <b>${getModule(s, t.moduleId)?.name ?? ''}</b> · R vrider · Esc avbryter`;
  const rotName = ['↑ norr', '→ öster', '↓ söder', '← väster'][ui.rot];
  const hint = ui.view === 'floor'
    ? 'WASD gå · håll vänster på malm för att bryta · högerklick riv · R vrid · E bänken · hjul zooma'
    : (s.phase === 'bench' ? 'Klicka på en lucka för att lägga i malm ur ryggsäcken · byggen kostar ur ryggsäcken · E lämna' : 'Ritbordet är gratis · inportar matas obegränsat i provkörningen · Tab lämna');
  setHTML('toolbar', `<div class="row tbextra">${extra}<span class="spacer"></span><span class="muted">riktning ${rotName}</span></div>
    <div class="tbrow">${buttons}</div><div class="muted hint">${hint}</div>`);
}

/** Bergslagets beställning (kolgrenen), som HTML under Norrskens. */
function sideOrderHtml(): string {
  if (!hasUnlock(s, 'kol')) return '';
  const o = currentSideOrder(s);
  if (!o) return '<h3 style="margin-top:10px">Bergslaget</h3><div class="muted">Alla beställningar klara.</div>';
  let prog = '';
  if (o.kind === 'count') {
    const n = s.sideCount ?? 0;
    prog = `<div>${n} / ${o.amount}</div><div class="bar"><i style="width:${Math.min(1, n / o.amount) * 100}%"></i></div>
      ${s.phase === 'floor' ? '<div class="muted">Räknas vid lastkajen.</div>' : ''}`;
  } else {
    const rate = flowRate(s, o.item);
    prog = `<div>Vid lastkajen: <b class="${rate >= o.amount ? 'ok' : ''}">${fmt(rate)}/min</b> av ${o.amount}/min</div>
      <div class="bar"><i style="width:${Math.min(100, (rate / o.amount) * 100)}%"></i></div>
      <div class="muted" style="margin-top:4px">Hållen tid: ${fmt((s.sideHold ?? 0) / 1200)} av ${o.minutes} min</div>`;
  }
  const un = o.unlocks.map((u) => (u.startsWith('recipe:') ? `ritning ${recipeName(u.slice(7) as RecipeId).toLowerCase()}` : u)).join(', ');
  return `<h3 style="margin-top:10px">Bergslaget ${o.id} av ${SIDE_ORDERS.length}</h3>
    <div style="font-size:15px;margin-bottom:4px">${dot(o.item)}<b>${o.text}</b></div>
    ${prog}
    <div class="muted" style="margin-top:6px">${o.flavor}</div>
    <div class="muted" style="margin-top:6px">Ger: ${un}</div>`;
}

function renderOrder() {
  const o = ORDERS[s.orderIdx];
  if (!o) {
    const r = s.records;
    setHTML('order', `<h3>Alla beställningar klara</h3>
      <div>Sondmodul nu: <b>${fmt(flowRate(s, 'sondmodul'))}/min</b></div>
      <h3 style="margin-top:8px">Frivilliga rekord</h3>
      <div>Högsta takt: <b>${fmt(r.bestRate)}/min</b></div>
      <div>Minsta yta för 6/min: <b>${r.minArea ?? '–'}</b> rutor</div>
      <div>Lägsta kostnad för 6/min: <b>${r.minCost ?? '–'}</b></div>${sideOrderHtml()}`);
    return;
  }
  let prog = '';
  if (o.kind === 'count') {
    const p = Math.min(1, s.orderCount / o.amount);
    prog = `<div>${s.orderCount} / ${o.amount}</div><div class="bar"><i style="width:${p * 100}%"></i></div>`;
  } else {
    const rate = flowRate(s, o.item);
    const hold = s.flowHold / ((o.minutes ?? 1) * 1200);
    prog = `<div>Vid lastkajen: <b class="${rate >= o.amount ? 'ok' : ''}">${fmt(rate)}/min</b> av ${o.amount}/min</div>
      <div class="bar"><i style="width:${Math.min(100, (rate / o.amount) * 100)}%"></i></div>
      <div class="muted" style="margin-top:4px">Hållen tid: ${fmt(s.flowHold / 1200)} av ${o.minutes} min</div>
      <div class="bar"><i style="width:${Math.min(1, hold) * 100}%;background:var(--warn)"></i></div>`;
  }
  const unlockNames: Record<string, string> = {
    belt: 'Rullband', drill: 'Borr', montering: 'Montering', splitter: 'Delare', floor: 'Försegling', bridge: 'Bandbro',
    ugn: 'Ugn', sorter: 'Sorterare', kol: 'Kol', smaltverk: 'Smältverk',
  };
  const un = o.unlocks.map((u) => (u.startsWith('recipe:') ? `recept ${recipeName(u.slice(7) as RecipeId).toLowerCase()}` : unlockNames[u])).join(', ');
  setHTML('order', `<h3>Beställning ${o.id} av ${ORDERS.length} · Norrsken Rymdteknik</h3>
    <div style="font-size:15px;margin-bottom:4px">${dot(o.item)}<b>${o.text}</b></div>
    ${prog}
    <div class="muted" style="margin-top:6px">${o.flavor}</div>
    ${un ? `<div class="muted" style="margin-top:6px">Låser upp: ${un}</div>` : ''}
    ${Object.keys(o.reward).length ? `<div class="muted">Betalning: ${costHtml(o.reward)}</div>` : ''}${sideOrderHtml()}`);
}

function bomOfBench(): Cost {
  const c: Cost = {};
  for (const e of s.bench.grid.entities) {
    let k: Cost = {};
    if (e.kind === 'machine') k = MACHINES[e.mtype].cost;
    else if (e.kind === 'belt' || e.kind === 'splitter' || e.kind === 'sorter' || e.kind === 'bridge') k = LOGISTICS_COST[e.kind];
    for (const [it, n] of Object.entries(k) as [Item, number][]) c[it] = (c[it] ?? 0) + n;
  }
  return c;
}

function renderDesign() {
  if (ui.view !== 'bench') { setHTML('design', ''); $('design').style.display = 'none'; return; }
  $('design').style.display = '';
  if (s.phase === 'bench') {
    const open = hasUnlock(s, 'floor');
    setHTML('design', `<h3>Arbetsbänken</h3>
      <div class="muted">Luckorna till vänster fylls när du klickar på dem (malm ur ryggsäcken) eller av band från borrar i världen. Det som når Förråd hamnar i ryggsäcken.</div>
      <div class="row" style="margin-top:8px"><button class="primary" data-act="seal" ${open ? '' : 'disabled'}>Försegla bänken</button></div>
      <div class="muted">${open ? 'Allt på bänken blir en container du ställer ut i världen.' : 'Låses upp när 20 motorer är tillverkade.'}</div>`);
    return;
  }
  const b = s.bench;
  const def = b.editing ? getModule(s, b.editing) : null;
  const box = boxSize(b.frame);
  const rates = benchRates(s);
  const outs = Object.entries(rates).filter(([k, v]) => v > 0 && b.ports.find((p) => `${p.edge}:${p.offset}` === k.split('|')[0])?.dir === 'out');
  setHTML('design', `<h3>Ritbordet</h3>
    ${def ? `<div class="row">Redigerar <input data-change="modname" value="${def.name}" size="14"> v${def.versions.length}</div>` : '<div>Ny modul (inte förseglad än)</div>'}
    <div class="row">Ram ${b.frame.w}×${b.frame.h}
      <button data-act="frame:-1:0">B−</button><button data-act="frame:1:0">B+</button>
      <button data-act="frame:0:-1">H−</button><button data-act="frame:0:1">H+</button></div>
    <div class="muted">Container: ${box.w}×${box.h} rutor · kostnad per kopia: ${costHtml(bomOfBench())}</div>
    <div class="muted" style="margin-top:4px">Provkörning: ${outs.length ? outs.map(([k, v]) => `${dot(k.split('|')[1] as Item)}${fmt(v)}/min`).join(' ') : 'ingen utproduktion än'}</div>
    <div class="row" style="margin-top:8px">
      <button class="primary" data-act="seal">${def ? 'Försegla igen' : 'Försegla'}</button>
      <button data-act="newdesign">Ny modul</button>
    </div>`);
}

function renderLibrary() {
  if (s.phase !== 'floor') { setHTML('library', ''); $('library').style.display = 'none'; return; }
  $('library').style.display = '';
  const rows = s.library.map((m) => {
    const v = m.versions[m.versions.length - 1];
    const copies = s.floor.entities.filter((e): e is InstanceE => e.kind === 'instance' && e.moduleId === m.id);
    const pending = copies.filter((c) => c.pendingVersion !== null).length;
    const stale = copies.filter((c) => c.stale).length;
    const placing = ui.tool.kind === 'copy' && ui.tool.moduleId === m.id;
    return `<div class="lib">
      <div><b>${m.name}</b> <span class="muted">v${m.versions.length} · ${v.card.box.w}×${v.card.box.h} · ${copies.length} st</span>
        ${pending ? `<span class="warn"> · ${pending} väntar</span>` : ''}${stale ? `<span class="bad"> · ${stale} får inte plats</span>` : ''}</div>
      <div class="muted">in: ${flows(v.card.inputs)}</div>
      <div class="muted">ut: ${flows(v.card.outputs)} per min</div>
      <div class="row"><button data-act="lib-place:${m.id}" class="${placing ? 'on' : ''}">Ställ ut ${s.freeCopies ? '(gratis)' : `(${costHtml(v.card.cost)})`}</button>
        <button data-act="lib-open:${m.id}">Öppna</button></div>
    </div>`;
  }).join('');
  setHTML('library', `<h3>Containrar</h3>${rows || '<div class="muted">Inga moduler än.</div>'}`);
}

function selectedEntity(): Entity | null {
  if (!ui.selected) return null;
  return gridOf(ui.selected.view).entities.find((e) => e.id === ui.selected!.id) ?? null;
}

function renderInspector() {
  const e = selectedEntity();
  if (!e || ui.selected!.view !== ui.view) { setHTML('inspector', ''); $('inspector').style.display = 'none'; return; }
  $('inspector').style.display = '';
  let html = '';
  switch (e.kind) {
    case 'machine': {
      const def = MACHINES[e.mtype];
      const recipes = (def.recipes ?? []).filter((r) => hasUnlock(s, `recipe:${r}`));
      const st = { work: '<span class="ok">arbetar</span>', starve: `<span class="bad">väntar${e.missing ? ' på ' + itemName(e.missing).toLowerCase() : ''}</span>`, block: '<span class="warn">blockerad – utgången är full</span>', idle: 'står still' }[e.status];
      html = `<h3>${def.name}</h3>
        ${def.recipes ? `<div class="row">Recept: <select data-change="sel-recipe">${recipes.map((r) => `<option value="${r}" ${r === e.recipe ? 'selected' : ''}>${recipeName(r)}</option>`).join('')}</select></div>` : ''}
        <div>${st}</div><div class="muted">I arbete: ${Math.round(e.util * 100)} %</div>`;
      break;
    }
    case 'drill':
      {
      let left = 0;
      for (let dy = 0; dy < e.h; dy++) for (let dx = 0; dx < e.w; dx++) if (oreKind(s, e.x + dx, e.y + dy) === e.item) left += oreLeft(s, e.x + dx, e.y + dy);
      const rate = Math.round(TICKS_PER_MIN / tuning.drillTicks);
      html = `<h3>Borr</h3><div>${e.item ? `${dot(e.item)}${itemName(e.item)} · ${rate}/min` : 'ingen malm'}</div>`
        + (e.empty || left <= 0
          ? '<div class="warn">Fältet under borren är tomt. Riv den och ställ den på ny malm.</div>'
          : `<div class="muted">I arbete: ${Math.round(e.util * 100)} %${e.out >= 2 ? ' · <span class="warn">utgången är full</span>' : ''}</div>
             <div class="muted">${left} malm kvar under borren (räcker cirka ${Math.round(left / rate)} min)</div>`);
    }
      break;
    case 'sorter':
      html = `<h3>Sorterare</h3><div class="row">Skickar ${itemSelect('sel-filter', e.filter, ITEMS)} åt vänster, resten rakt fram.</div>`;
      break;
    case 'instance': {
      const def = getModule(s, e.moduleId)!;
      const v = getVersion(s, e.moduleId, e.version)!;
      const f = e.flow;
      const reason = f.status === 'work' ? '<span class="ok">arbetar</span>'
        : f.reason === 'väntar på material' ? '<span class="warn">uppgraderingen väntar på material</span>'
          : f.status === 'block' ? '<span class="warn">blockerad – utporten kan inte lämna ifrån sig</span>'
            : f.reason === 'startar' ? 'startar' : `<span class="bad">svälter på ${itemName(f.reason as Item).toLowerCase()}</span>`;
      html = `<h3>${def.name} v${e.version}${e.version < def.versions.length ? ` <span class="warn">(v${def.versions.length} finns)</span>` : ''}</h3>
        <div>${reason}</div>
        <div class="muted">Utnyttjande: ${Math.round(f.util * 100)} %</div><div class="bar"><i style="width:${Math.round(f.util * 100)}%"></i></div>
        <div class="muted" style="margin-top:4px">in: ${flows(v.card.inputs)}</div>
        <div class="muted">ut: ${flows(v.card.outputs)} per min</div>
        ${e.stale ? '<div class="bad">Får inte plats med den nya versionen. Flytta det som står i vägen.</div>' : ''}
        <div class="row" style="margin-top:6px">
          <button data-act="insyn:${e.id}" class="${ui.insynId === e.id ? 'on' : ''}">Insyn (I)</button>
          <button data-act="lib-open:${e.moduleId}">Öppna original</button>
          ${e.stale || (e.version < def.versions.length && e.pendingVersion === null) ? `<button data-act="retry:${e.id}">Uppdatera</button>` : ''}
        </div>`;
      break;
    }
    case 'source':
      html = `<h3>${e.role === 'hatch' ? 'Lucka' : 'Inport (provkörning)'}</h3>
        <div>${dot(e.item)}${itemName(e.item)}</div>
        ${e.role === 'hatch' ? `<div class="muted">I luckan: ${Math.floor(e.stock)} av ${e.cap} · klicka för att fylla på ur ryggsäcken</div>` : ''}`;
      break;
    case 'sink':
      html = `<h3>${e.role === 'store' ? (ui.view === 'floor' ? 'Lastkajen' : 'Förråd') : 'Utport (provkörning)'}</h3><div class="muted">${(Object.entries(e.counts) as [Item, number][]).map(([it, n]) => `${dot(it)}${n}`).join(' ') || 'inget levererat'}</div>`;
      break;
    case 'bridge':
      html = '<h3>Bandbro</h3><div class="muted">Två band korsar utan att blandas. Varje vara fortsätter rakt fram i den riktning den kom in. 120 varor/min per riktning.</div>';
      break;
    case 'workbench':
      html = '<h3>Arbetsbänken</h3><div class="muted">Tryck E när du står vid den.</div>';
      break;
    default:
      html = `<h3>${{ belt: 'Rullband', splitter: 'Delare' }[e.kind as 'belt' | 'splitter']}</h3><div class="muted">120 varor/min</div>`;
  }
  setHTML('inspector', html);
}

function renderMessages() {
  const now = performance.now();
  ui.errors = ui.errors.filter((x) => x.until > now);
  const gm = s.messages.slice(-1).filter((m) => s.tick - m.tick < 20 * 30);
  setHTML('msgs', [...gm.map((m) => `<div>${m.text}</div>`), ...ui.errors.map((x) => `<div class="err">${x.text}</div>`)].join(''));
}

function renderModal() {
  const m = $('modal');
  const pv = ui.preview;
  if (!pv) { m.style.display = 'none'; lastHtml.delete('modalBox'); return; }
  m.style.display = 'flex';
  const def = getModule(s, pv.moduleId)!;
  const rows = pv.rates.map((r) => {
    const d = r.before ? (r.after - r.before) / r.before : 1;
    const cls = r.after > r.before ? 'ok' : r.after < r.before ? 'bad' : 'muted';
    return `<tr><td>${dot(r.item)}${itemName(r.item)}</td><td>${fmt(r.before)}</td><td>→</td><td><b>${fmt(r.after)}</b>/min</td><td class="${cls}">${r.after === r.before ? '±0' : `${d > 0 ? '+' : ''}${Math.round(d * 100)} %`}</td></tr>`;
  }).join('');
  const pos = Object.fromEntries((Object.entries(pv.costPerCopy) as [Item, number][]).filter(([, n]) => n > 0));
  const neg = Object.fromEntries((Object.entries(pv.costPerCopy) as [Item, number][]).filter(([, n]) => n < 0).map(([k, n]) => [k, -n]));
  setHTML('modalBox', `<h3>Försegla igen: ${def.name} v${def.versions.length} → v${def.versions.length + 1}</h3>
    <table>${rows}</table>
    <div>Container: ${pv.prev.card.box.w}×${pv.prev.card.box.h} → <b>${pv.next.card.box.w}×${pv.next.card.box.h}</b></div>
    <div>Kopior som påverkas: <b>${pv.copies}</b></div>
    <div>Per kopia: ${Object.keys(pos).length ? `kostar ${costHtml(pos)}` : ''} ${Object.keys(neg).length ? `<span class="ok">tillbaka ${costHtml(neg)}</span>` : ''} ${!Object.keys(pv.costPerCopy).length ? 'ingen skillnad' : ''}</div>
    ${pv.portChanges.length ? `<div class="bad">${pv.portChanges.length} port(ar) flyttas eller försvinner – anslutna band kan sluta fungera.</div>` : '<div class="muted">Inga portar flyttas.</div>'}
    ${pv.newPorts ? `<div class="warn">${pv.newPorts} ny(a) port(ar). Varje kopia svälter tills banden dras dit – en container behöver alla sina inflöden.</div>` : ''}
    ${pv.blocked ? `<div class="bad">${pv.blocked} kopior får inte plats och stannar på gammal version.</div>` : ''}
    ${pv.removedPorts.length ? `<div class="muted">${pv.removedPorts.length} oanvänd(a) port(ar) tas bort.</div>` : ''}
    <div class="row" style="margin-top:12px">
      <button class="primary" data-act="reseal:update">Uppdatera alla</button>
      <button data-act="reseal:fork">Spara som ny modul</button>
      <button data-act="reseal:cancel">Avbryt</button>
    </div>`);
}

let showHelp = !demo && s.tick < 20;
function renderHelp() {
  $('help').style.display = showHelp ? 'flex' : 'none';
}

// ---------- forskning och karta ----------

let overlay: 'research' | 'map' | null = null;

function toggleOverlay(which: 'research' | 'map') {
  overlay = overlay === which ? null : which;
  renderOverlays();
}

function renderOverlays() {
  $('research').style.display = overlay === 'research' ? 'block' : 'none';
  $('map').style.display = overlay === 'map' ? 'block' : 'none';
  if (overlay === 'research') renderResearch();
  if (overlay === 'map') renderMap();
}

function renderResearch() {
  const open = researchOpen(s);
  const cols = (['Logistik', 'Utvinning', 'Skala'] as const).map((track) => {
    const cards = RESEARCH.filter((r) => r.track === track).map((r) => {
      const st = researchState(s, r.id);
      let foot = '';
      if (st === 'done') foot = '<div class="ok">Klar</div>';
      else if (st === 'active') {
        const paid = (Object.entries(r.cost) as [Item, number][]).map(([it, n]) => `${dot(it)}${s.researchPaid?.[it] ?? 0}/${n}`).join(' ');
        foot = `<div class="bar"><i style="width:${researchProgress(s) * 100}%"></i></div><div class="muted">${paid}</div>
          <button data-act="research-stop">Avbryt (varorna kommer tillbaka)</button>`;
      } else if (st === 'open' && open) foot = `<button data-act="research-start:${r.id}">Forska</button>`;
      else if (st === 'locked' && r.needs) foot = `<div class="muted">Kräver ${researchDef(r.needs)?.name}</div>`;
      return `<div class="card ${st === 'done' ? 'done' : ''} ${st === 'locked' || !open ? 'locked' : ''}">
        <b>${r.name}</b><div class="muted">${r.text}</div><div>Kostar ${costHtml(r.cost)}</div>${foot}</div>`;
    }).join('');
    return `<div><div class="muted">${track.toUpperCase()}</div>${cards}</div>`;
  }).join('');
  setHTML('research', `<div class="row"><h3 style="flex:1;margin:0">Forskning</h3><button data-act="research">Stäng (F)</button></div>
    <div class="muted">${open ? 'Ett projekt i taget. Varorna dras ur ryggsäcken medan projektet pågår, så det du levererar till lastkajen blir forskning.' : 'Forskningen öppnar när du har förseglat din första container.'}</div>
    <div class="cols">${cols}</div>`);
}

const MAP_COLORS: Partial<Record<Item, string>> = { metall: '#c2c8d2', koppar: '#e08a45', kisel: '#7f95ff', kol: '#15161a' };

function renderMap() {
  const cv = $('mapCanvas') as HTMLCanvasElement;
  const c = cv.getContext('2d')!;
  const k = 4;
  c.fillStyle = '#3d5e2e';
  c.fillRect(0, 0, cv.width, cv.height);
  const put = (x: number, y: number, w: number, h: number, col: string) => { c.fillStyle = col; c.fillRect((x - WORLD_X0) * k, (y - WORLD_Y0) * k, w * k, h * k); };
  for (let y = WORLD_Y0; y < WORLD_Y0 + WORLD_H; y++) for (let x = WORLD_X0; x < WORLD_X0 + WORLD_W; x++) {
    const it = oreKind(s, x, y);
    if (it) put(x, y, 1, 1, oreLeft(s, x, y) > 0 ? MAP_COLORS[it] ?? ITEM_INFO[it].color : '#544a38');
  }
  put(GARAGE.x, GARAGE.y, GARAGE.w, GARAGE.h, '#99998f');
  put(DELIVERY.x, DELIVERY.y, DELIVERY.w, DELIVERY.h, '#d8d8cc');
  for (const e of s.floor.entities) {
    const col = e.kind === 'instance' ? '#4aa0e8' : e.kind === 'drill' ? '#e0b040' : e.kind === 'workbench' ? '#b07a45' : e.kind === 'sink' ? '#d8d8cc' : '#292b33';
    put(e.x, e.y, e.w, e.h, col);
  }
  put(Math.floor(s.player.x) - 1, Math.floor(s.player.y) - 1, 3, 3, '#e03030');
  put(Math.floor(s.player.x), Math.floor(s.player.y), 1, 1, '#ffffff');
  const sw = (col: string, name: string) => `<span style="color:${col}">■</span> ${name}`;
  setHTML('mapLegend', [...RAW.map((it) => sw(it === 'kol' ? '#70757f' : MAP_COLORS[it] ?? '#fff', it === 'kol' ? 'Kol (svart)' : itemName(it))),
    sw('#e03030', 'du'), sw('#99998f', 'garaget och lastkajen'), sw('#4aa0e8', 'containrar'), sw('#e0b040', 'borrar')].join(' &nbsp; ')
    + '<br>Fälten nära garaget är små. De stora fälten ligger i väster.');
}

function renderPanels() {
  if (overlay) renderOverlays();
  renderTop();
  renderToolbar();
  renderOrder();
  renderDesign();
  renderLibrary();
  renderInspector();
  renderMessages();
  renderModal();
  renderHelp();
}

// ---------- klick i paneler ----------

document.addEventListener('click', (e) => {
  const el = (e.target as HTMLElement).closest('[data-act]') as HTMLElement | null;
  if (!el) return;
  const [act, a, b] = el.dataset.act!.split(':');
  switch (act) {
    case 'bench':
      if (ui.view === 'bench') closeBench();
      else openBench(s.phase === 'floor');
      break;
    case 'speed': ui.speed = Number(a); break;
    case 'tool': {
      const p = palette()[Number(a)];
      if (p) setTool(p.tool);
      break;
    }
    case 'seal': doSeal(); break;
    case 'newdesign':
      if (benchHasContent(s) && !s.bench.editing && !confirm('Ritbordet har en oförseglad design. Rensa den?')) return;
      newDesign(s);
      break;
    case 'frame': err(setFrame(s, s.bench.frame.w + Number(a), s.bench.frame.h + Number(b))); break;
    case 'lib-place': closeBench(); setTool({ kind: 'copy', moduleId: a }); break;
    case 'lib-open':
      if (benchHasContent(s) && !s.bench.editing && !confirm('Ritbordet har en oförseglad design. Ersätt den?')) return;
      openModule(s, a);
      openBench(true);
      setTool({ kind: 'select' });
      break;
    case 'insyn': toggleInsyn(Number(a)); break;
    case 'retry': retryUpgrade(s, Number(a)); break;
    case 'reseal': resealChoice(a as 'update' | 'fork' | 'cancel'); break;
    case 'export': exportJson(); break;
    case 'help': showHelp = !showHelp; break;
    case 'research': toggleOverlay('research'); break;
    case 'map': toggleOverlay('map'); break;
    case 'research-start': err(startResearch(s, a)); renderOverlays(); break;
    case 'research-stop': stopResearch(s); renderOverlays(); break;
    case 'craft': err(queueCraft(s, a as HandRecipe)); renderTop(); break;
    case 'closehelp': showHelp = false; break;
    case 'reset':
      if (!confirm('Starta ett nytt spel? Det sparade spelet och loggen raderas. Exportera loggen först om du vill behålla den.')) return;
      s = newGame();
      ui.view = 'floor'; ui.camInit = false; ui.selected = null; setTool({ kind: 'select' });
      previews.clear();
      save();
      break;
  }
  renderPanels();
});

document.addEventListener('change', (e) => {
  const el = e.target as HTMLSelectElement | HTMLInputElement;
  const act = el.dataset.change;
  if (!act) return;
  const sel = selectedEntity();
  switch (act) {
    case 'recipe': ui.recipe = el.value as RecipeId; setTool({ kind: 'machine', mtype: 'montering', recipe: ui.recipe }); break;
    case 'filter': ui.filter = el.value as Item; setTool({ kind: 'sorter', filter: ui.filter }); break;
    case 'inport-item': ui.inportItem = el.value as Item; setTool({ kind: 'inport', item: ui.inportItem }); break;
    case 'sel-recipe': if (sel) setRecipe(s, sel.id, el.value as RecipeId); break;
    case 'sel-filter': if (sel) setSorterFilter(s, ui.view, sel.id, el.value as Item); break;
    case 'modname': if (s.bench.editing) renameModule(s, s.bench.editing, el.value); break;
  }
  renderPanels();
});

// ---------- spöke för byggverktyg ----------

function ghost(): Ghost | null {
  const h = ui.hover;
  const t = ui.tool;
  if (!h || ui.drag) return null;
  let w = 1, hh = 1, label = '';
  let paid = ui.view === 'floor' || s.phase === 'bench';
  let cost: Cost = {};
  switch (t.kind) {
    case 'belt': cost = LOGISTICS_COST.belt; break;
    case 'splitter': cost = LOGISTICS_COST.splitter; break;
    case 'bridge': cost = LOGISTICS_COST.bridge; label = 'Bandbro'; break;
    case 'sorter': cost = LOGISTICS_COST.sorter; break;
    case 'drill': w = 2; hh = 2; cost = LOGISTICS_COST.drill; label = 'Borr'; break;
    case 'machine': {
      const d = MACHINES[t.mtype];
      const sz = rotatedSize(d.w, d.h, ui.rot);
      w = sz.w; hh = sz.h; cost = d.cost; label = d.name;
      break;
    }
    case 'copy': {
      if (ui.view !== 'floor') return null;
      const def = getModule(s, t.moduleId);
      if (!def) return null;
      const v = def.versions[def.versions.length - 1];
      const b = boxSize(v.frame);
      const sz = rotatedSize(b.w, b.h, ui.rot);
      w = sz.w; hh = sz.h; cost = v.card.cost; label = def.name;
      if (s.freeCopies > 0) paid = false;
      break;
    }
    default: return null;
  }
  const onBelt = t.kind === 'bridge' && entityAt(gridOf(ui.view), h.x, h.y)?.kind === 'belt';
  let ok = inBounds(s, ui.view, h.x, h.y, w, hh) && (onBelt || isFree(gridOf(ui.view), h.x, h.y, w, hh))
    && (!paid || (Object.entries(cost) as [Item, number][]).every(([it, n]) => (s.store[it] ?? 0) >= n));
  if (ui.view === 'floor' && !inReach(s, h.x, h.y, w, hh)) { ok = false; label = 'för långt bort'; }
  if (t.kind === 'drill' && ![0, 1].some((dx) => [0, 1].some((dy) => oreAt(s, h.x + dx, h.y + dy)))) { ok = false; label = 'ingen malm'; }
  return { x: h.x, y: h.y, w, h: hh, ok, rot: ui.rot, label };
}

// ---------- loop ----------

let last = performance.now();
let acc = 0;
let lastPanels = 0;
let lastSave = performance.now();

function updateParticles(dt: number) {
  const m = s.mining;
  if (m && m.count !== ui.lastMineCount) {
    const it = oreAt(s, m.x, m.y);
    if (it) for (let i = 0; i < 8; i++) {
      ui.particles.push({ x: m.x + 0.5, y: m.y + 0.5, vx: (Math.random() - 0.5) * 4, vy: (Math.random() - 0.5) * 4 - 1, life: 1, color: ITEM_INFO[it].color });
    }
    ui.lastMineCount = m.count;
  } else if (m && Math.random() < 0.3) {
    ui.particles.push({ x: m.x + 0.5, y: m.y + 0.5, vx: (Math.random() - 0.5) * 2, vy: -Math.random() * 1.5, life: 0.6, color: '#bbb' });
  }
  for (const p of ui.particles) { p.x += p.vx * dt; p.y += p.vy * dt; p.vy += 4 * dt; p.life -= dt * 1.6; }
  ui.particles = ui.particles.filter((p) => p.life > 0);
}

function step(dt: number) {
  // gubben går i realtid (inte i spelhastighet), men står still vid paus och inne i bänken
  if (ui.speed > 0 && ui.view === 'floor' && !ui.preview) {
    let dx = 0, dy = 0;
    if (ui.keys.has('w') || ui.keys.has('arrowup')) dy -= 1;
    if (ui.keys.has('s') || ui.keys.has('arrowdown')) dy += 1;
    if (ui.keys.has('a') || ui.keys.has('arrowleft')) dx -= 1;
    if (ui.keys.has('d') || ui.keys.has('arrowright')) dx += 1;
    movePlayer(s, dx, dy, dt);
  } else s.player.walking = false;
  // fortsätt bryta medan knappen hålls
  if (ui.mouseDown && ui.tool.kind === 'select' && ui.view === 'floor' && ui.hover && s.mining) setMining(s, ui.hover);
}

function frame(now: number) {
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  ui.time += dt;
  step(dt);
  if (ui.speed > 0) {
    acc += dt * 1000 * ui.speed;
    s.playMs += dt * 1000;
  }
  const all = insynAll();
  if (all && !ui.insynZoomLogged) { logEvent(s, 'insyn', { mode: 'zoom' }); ui.insynZoomLogged = true; }
  if (!all) ui.insynZoomLogged = false;
  let steps = 0;
  while (acc >= 50 && steps < 16) {
    tick(s);
    for (const k of previewsUsed) {
      const g = previews.get(k);
      if (g) tickGrid(g, { getVersion: () => undefined });
    }
    acc -= 50;
    steps++;
  }
  if (steps >= 16) acc = 0;
  previewsUsed.clear();
  updateParticles(dt);
  const target = ui.view === 'bench' ? 1 : 0;
  ui.benchT += Math.sign(target - ui.benchT) * Math.min(Math.abs(target - ui.benchT), dt * 5);
  updateWorldCam(dt);
  draw();
  if (now - lastPanels > 200) { renderPanels(); lastPanels = now; }
  if (now - lastSave > 10000) { save(); lastSave = now; }
  requestAnimationFrame(frame);
}

function draw() {
  render(c2d, s, {
    view: ui.view, benchT: ui.benchT, cam: ui.cam, benchCam: benchCam(), hover: ui.hover, ghost: ghost(),
    selectedId: ui.selected?.view === ui.view ? ui.selected.id : null,
    insynAll: insynAll(), insynId: ui.insynId, preview: previewGrid,
    rates: ui.benchT > 0 ? benchRates(s) : {},
    time: ui.time, particles: ui.particles,
    showReach: ui.tool.kind !== 'select' && ui.tool.kind !== 'remove',
  });
  // tips när gubben står vid bänken
  if (ui.view === 'floor' && ui.benchT === 0 && nearWorkbench(s)) {
    c2d.font = 'bold 14px system-ui';
    c2d.textAlign = 'center';
    c2d.textBaseline = 'middle';
    const tx = ui.cam.x + s.player.x * T * ui.cam.z, ty = ui.cam.y + (s.player.y - 0.9) * T * ui.cam.z;
    c2d.fillStyle = 'rgba(0,0,0,0.65)';
    c2d.fillRect(tx - 100, ty - 12, 200, 24);
    c2d.fillStyle = '#ffe2b8';
    c2d.fillText('Tryck E – gå in i bänken', tx, ty);
  }
}

window.addEventListener('pagehide', () => { logEvent(s, 'session_end'); save(); });
document.addEventListener('visibilitychange', () => { if (document.hidden) save(); });

// Felsökning och automatiska prov i webbläsaren
(window as unknown as { skala: unknown }).skala = {
  get state() { return s; },
  ui,
  /** Kör n ticks direkt (för prov när fliken ligger i bakgrunden). */
  step(n: number) {
    for (let i = 0; i < n; i++) {
      tick(s);
      for (const k of previewsUsed) { const g = previews.get(k); if (g) tickGrid(g, { getVersion: () => undefined }); }
    }
    ui.benchT = ui.view === 'bench' ? 1 : 0;
    updateWorldCam(1);
    renderPanels();
    draw();
  },
  /** Gå i en riktning i ett antal sekunder (för prov). */
  walk(dx: number, dy: number, seconds: number) {
    for (let i = 0; i < seconds * 20; i++) movePlayer(s, dx, dy, 0.05);
    s.player.walking = false;
  },
  openBench: () => openBench(true),
  /** Skärmposition för mitten av en ruta i aktuell vy (för prov). */
  cellToScreen(x: number, y: number) {
    const k = activeCam();
    return { x: k.x + (x + 0.5) * T * k.z, y: k.y + (y + 0.5) * T * k.z };
  },
  closeBench,
  WORLD: { W: WORLD_W, H: WORLD_H },
};

renderPanels();
requestAnimationFrame(frame);
