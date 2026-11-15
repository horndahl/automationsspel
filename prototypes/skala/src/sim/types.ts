import type { Item, MachineType, RecipeId } from './balance';

export type Dir = 0 | 1 | 2 | 3; // N, Ö, S, V
export const DX = [0, 1, 0, -1];
export const DY = [-1, 0, 1, 0];
export const opposite = (d: Dir): Dir => ((d + 2) % 4) as Dir;
export const left = (d: Dir): Dir => ((d + 3) % 4) as Dir;
export const right = (d: Dir): Dir => ((d + 1) % 4) as Dir;
export const DIR_NAME = ['N', 'Ö', 'S', 'V'];

interface Base {
  id: number;
  x: number;
  y: number;
  w: number;
  h: number;
  rot: Dir;
}

export interface BeltE extends Base { kind: 'belt'; item: Item | null; prog: number }
export interface SplitterE extends Base { kind: 'splitter'; item: Item | null; ptr: number }
export interface SorterE extends Base { kind: 'sorter'; item: Item | null; filter: Item }
/** Bandbro: två körfält, ett per axel. En vara fortsätter i den riktning den kom in. */
export interface BridgeLane { item: Item; dir: Dir; prog: number }
export interface BridgeE extends Base { kind: 'bridge'; lanes: [BridgeLane | null, BridgeLane | null] }

export type MachineStatus = 'idle' | 'work' | 'starve' | 'block';
export interface MachineE extends Base {
  kind: 'machine';
  mtype: MachineType;
  recipe: RecipeId | null;
  inBuf: Partial<Record<Item, number>>;
  out: number;
  prog: number; // -1 = står still
  util: number; // glidande andel tid i arbete
  status: MachineStatus;
  missing: Item | null;
}

export interface SourceE extends Base {
  kind: 'source';
  item: Item;
  role: 'hatch' | 'dock' | 'test';
  rate: number; // per minut, 0 = obegränsat
  stock: number;
  cap: number;
  acc: number;
  emitted: number;
  portId?: string;
}

export interface SinkE extends Base {
  kind: 'sink';
  role: 'store' | 'trash' | 'test';
  counts: Partial<Record<Item, number>>;
  portId?: string;
}

export interface FlowState {
  inBuf: Record<string, number>; // per portId
  outAcc: Record<string, number>; // per `${portId}|${item}`
  util: number;
  status: 'work' | 'starve' | 'block';
  reason: string;
}

export interface InstanceE extends Base {
  kind: 'instance';
  moduleId: string;
  version: number;
  flow: FlowState;
  pendingVersion: number | null; // väntar på uppgradering
  stale: boolean; // kan inte uppgraderas (krock)
  flash: number; // ticks kvar av uppgraderingsblink
}

/** Borr på malmfält (2x2). */
export interface DrillE extends Base { kind: 'drill'; item: Item | null; prog: number; out: number; util: number; empty?: boolean; n?: number }

/** Arbetsbänken i världen. Dess portar är bänkens portar (bänkfasen). */
export interface WorkbenchE extends Base { kind: 'workbench' }

export type Entity = BeltE | SplitterE | SorterE | BridgeE | MachineE | SourceE | SinkE | InstanceE | DrillE | WorkbenchE;
export type EntityKind = Entity['kind'];

export interface Grid {
  entities: Entity[];
  nextId: number;
  rev: number;
}

export interface PortDef {
  edge: Dir;
  offset: number;
  dir: 'in' | 'out';
  item: Item | null; // inportar har en vara, utportar null
}
export const portId = (p: { edge: Dir; offset: number }) => `${p.edge}:${p.offset}`;

export interface CardFlow { port: string; item: Item; rate: number }
export interface Card {
  inputs: CardFlow[];
  outputs: CardFlow[];
  cost: Partial<Record<Item, number>>;
  box: { w: number; h: number };
  machines: number;
}

export interface ModuleVersion {
  frame: { w: number; h: number };
  entities: Entity[]; // bänkens innehåll, koordinater inom ramen
  ports: PortDef[];
  card: Card;
}

export interface ModuleDef {
  id: string;
  name: string;
  versions: ModuleVersion[]; // index + 1 = versionsnummer
}

export interface SimCtx {
  getVersion(moduleId: string, version: number): ModuleVersion | undefined;
}
