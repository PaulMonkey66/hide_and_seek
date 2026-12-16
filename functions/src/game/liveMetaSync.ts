import { getDatabase } from 'firebase-admin/database';

export interface LiveMetaPayload {
  hostUid: string;
  hiderUid: string;
  playerUids: string[];
  trackerReversed?: boolean;
}

/** Builds clean RTDB `liveMeta/{gameId}` payload with boolean player membership map. */
export function buildLiveMetaPayload(meta: LiveMetaPayload): {
  hostUid: string;
  hiderUid: string;
  trackerReversed: boolean;
  players: Record<string, boolean>;
  updatedAtEpochMs: number;
} {
  const playersMap: Record<string, boolean> = {};
  for (const uid of meta.playerUids) {
    const clean = uid.trim();
    if (clean.length > 0) {
      playersMap[clean] = true;
    }
  }
  return {
    hostUid: meta.hostUid,
    hiderUid: meta.hiderUid,
    trackerReversed: meta.trackerReversed === true,
    players: playersMap,
    updatedAtEpochMs: Date.now(),
  };
}

/** Syncs participant & role metadata into RTDB `liveMeta/{gameId}` for security rules. */
export async function syncLiveMetaToRtdb(
  gameId: string,
  meta: LiveMetaPayload,
): Promise<void> {
  if (!gameId.trim()) return;
  const payload = buildLiveMetaPayload(meta);
  await getDatabase().ref(`liveMeta/${gameId}`).set(payload);
}

/** Removes all RTDB live location, breadcrumb, presence & meta nodes for a deleted game. */
export async function deleteLiveMetaFromRtdb(gameId: string): Promise<void> {
  if (!gameId.trim()) return;
  const db = getDatabase();
  await Promise.allSettled([
    db.ref(`liveMeta/${gameId}`).remove(),
    db.ref(`liveLocations/${gameId}`).remove(),
    db.ref(`liveBreadcrumbs/${gameId}`).remove(),
    db.ref(`presence/${gameId}`).remove(),
  ]);
}
