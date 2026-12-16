export const ROOM_CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
export const ROOM_CODE_LENGTH = 6;

export type GameScaleWire = 'small' | 'medium' | 'large';
export type UnitSystemWire = 'metric' | 'imperial';
export type PlayerRoleWire = 'hider' | 'seeker';
export type AnsweringModeWire =
  | 'manual'
  | 'auto_suggest'
  | 'auto_send'
  | 'ask_each';

export interface AnsweringPolicyWire {
  defaultMode: AnsweringModeWire;
  autoSendGraceSec: 30 | 45 | 60;
  categoryOverrides: {
    matching?: AnsweringModeWire;
    measuring?: AnsweringModeWire;
    radar?: AnsweringModeWire;
    thermometer?: AnsweringModeWire;
    tentacles?: AnsweringModeWire;
    photo: 'manual';
  };
}

export interface GamePlayerWire {
  uid: string;
  displayName: string;
  photoUrl?: string;
  role: PlayerRoleWire;
  joinedAtEpochMs: number;
}

const VALID_MODES = new Set<AnsweringModeWire>([
  'manual',
  'auto_suggest',
  'auto_send',
  'ask_each',
]);

/** Generates a 6-character unambiguous room code. */
export function generateRoomCode(rng: () => number = Math.random): string {
  let code = '';
  for (let i = 0; i < ROOM_CODE_LENGTH; i++) {
    const idx = Math.floor(rng() * ROOM_CODE_ALPHABET.length);
    code += ROOM_CODE_ALPHABET[Math.min(ROOM_CODE_ALPHABET.length - 1, Math.max(0, idx))];
  }
  return code;
}

/** Normalizes and validates a user-entered 6-character room code. */
export function normalizeRoomCode(raw: string): string {
  const cleaned = raw.replace(/[^a-zA-Z0-9]/g, '').toUpperCase();
  if (cleaned.length !== ROOM_CODE_LENGTH) {
    throw new Error('Room code must be 6 characters.');
  }
  return cleaned;
}

/** Normalizes answering policy while always locking Photos to `manual`. */
export function sanitizeAnsweringPolicy(raw: unknown): AnsweringPolicyWire {
  const obj = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const rawMode = String(obj.defaultMode ?? 'auto_send') as AnsweringModeWire;
  const defaultMode: AnsweringModeWire = VALID_MODES.has(rawMode)
    ? rawMode
    : 'auto_send';

  const rawGrace = Number(obj.autoSendGraceSec ?? 45);
  const autoSendGraceSec: 30 | 45 | 60 =
    rawGrace === 30 ? 30 : rawGrace === 60 ? 60 : 45;

  const rawOverrides = (
    obj.categoryOverrides && typeof obj.categoryOverrides === 'object'
      ? obj.categoryOverrides
      : {}
  ) as Record<string, unknown>;

  const pickOverride = (key: string): AnsweringModeWire | undefined => {
    const v = rawOverrides[key];
    if (typeof v !== 'string') return undefined;
    return VALID_MODES.has(v as AnsweringModeWire)
      ? (v as AnsweringModeWire)
      : undefined;
  };

  const overrides: AnsweringPolicyWire['categoryOverrides'] = {
    photo: 'manual',
  };
  for (const key of [
    'matching',
    'measuring',
    'radar',
    'thermometer',
    'tentacles',
  ] as const) {
    const val = pickOverride(key);
    if (val) overrides[key] = val;
  }

  return {
    defaultMode,
    autoSendGraceSec,
    categoryOverrides: overrides,
  };
}

/** Validates player counts & roles (1–4 in dev test mode; 2–4 in normal games). */
export function validateStartRoundPlayers(
  players: GamePlayerWire[],
  options?: { allowSoloDev?: boolean },
): void {
  const minPlayers = options?.allowSoloDev ? 1 : 2;
  if (players.length < minPlayers || players.length > 4) {
    throw new Error(
      options?.allowSoloDev
        ? 'Dev round requires 1 to 4 players.'
        : 'Round requires 2 to 4 players (1 Hider + 1–3 Seekers).',
    );
  }
  const hiders = players.filter((p) => p.role === 'hider');
  const seekers = players.filter((p) => p.role === 'seeker');
  const minSeekers = options?.allowSoloDev ? 0 : 1;
  if (hiders.length !== 1 || seekers.length < minSeekers || seekers.length > 3) {
    throw new Error(
      options?.allowSoloDev
        ? 'Dev round must have exactly 1 Hider and 0–3 Seekers.'
        : 'Round must have exactly 1 Hider and 1–3 Seekers.',
    );
  }
}

/** Assigns [targetUid] as the sole Hider and sets all other players to Seeker. */
export function assignHider(
  players: GamePlayerWire[],
  targetUid: string,
): GamePlayerWire[] {
  if (!players.some((p) => p.uid === targetUid)) {
    throw new Error('Selected player is not in this lobby.');
  }
  return players.map((p) => ({
    ...p,
    role: p.uid === targetUid ? 'hider' : 'seeker',
  }));
}

/** Shuffles player order randomly and assigns player 0 as Hider. */
export function randomizeRolesAndOrder(
  players: GamePlayerWire[],
  rng: () => number = Math.random,
): {
  players: GamePlayerWire[];
  rotationOrder: string[];
  currentHiderUid: string;
} {
  if (players.length === 0) {
    throw new Error('Cannot randomize empty lobby.');
  }
  const shuffled = [...players];
  for (let i = shuffled.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [shuffled[i], shuffled[j]] = [shuffled[j], shuffled[i]];
  }
  const currentHiderUid = shuffled[0].uid;
  const updated = assignHider(players, currentHiderUid);
  return {
    players: updated,
    rotationOrder: shuffled.map((p) => p.uid),
    currentHiderUid,
  };
}

/** Deep-clones a pack payload and strips undefined properties for Storage/Firestore. */
export function buildImmutableSnapshotJson<T>(packObj: T): T {
  if (!packObj || typeof packObj !== 'object') {
    throw new Error('Pack snapshot must be a non-empty object.');
  }
  return JSON.parse(JSON.stringify(packObj)) as T;
}
