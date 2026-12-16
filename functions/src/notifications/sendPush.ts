import { FieldValue, getFirestore, type Firestore } from 'firebase-admin/firestore';
import {
  getMessaging,
  type Messaging,
  type MulticastMessage,
} from 'firebase-admin/messaging';

export const HIDE_AND_SEEK_ALERT_CHANNEL_ID = 'hide_and_seek_alerts';

export interface PushMessagePayload {
  title: string;
  body: string;
  data: Record<string, string>;
}

export interface SendPushResult {
  targetedUids: string[];
  tokenCount: number;
  successCount: number;
  failureCount: number;
  prunedTokens: string[];
}

export interface SendPushDependencies {
  db?: Firestore;
  messaging?: Pick<Messaging, 'sendEachForMulticast'>;
}

const UNREGISTERED_ERROR_CODES = new Set<string>([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

/** Builds a high-priority Android + APNs FCM multicast message payload. */
export function buildMulticastMessage(
  tokens: string[],
  payload: PushMessagePayload,
): MulticastMessage {
  return {
    tokens,
    notification: {
      title: payload.title,
      body: payload.body,
    },
    data: payload.data,
    android: {
      priority: 'high',
      notification: {
        channelId: HIDE_AND_SEEK_ALERT_CHANNEL_ID,
        sound: 'default',
        defaultVibrateTimings: true,
      },
    },
    apns: {
      headers: {
        'apns-priority': '10',
      },
      payload: {
        aps: {
          sound: 'default',
          contentAvailable: true,
        },
      },
    },
  };
}

/**
 * Looks up `users/{uid}/private/pushTokens` for each targeted user, sends a
 * high-priority multicast FCM push, and prunes any invalid/unregistered tokens.
 */
export async function sendPushToUsers(
  uids: string[],
  payload: PushMessagePayload,
  deps: SendPushDependencies = {},
): Promise<SendPushResult> {
  const targetedUids = Array.from(
    new Set(uids.map((id) => id.trim()).filter((id) => id.length > 0)),
  );

  if (targetedUids.length === 0) {
    return {
      targetedUids: [],
      tokenCount: 0,
      successCount: 0,
      failureCount: 0,
      prunedTokens: [],
    };
  }

  const db = deps.db ?? getFirestore();
  const messaging = deps.messaging ?? getMessaging();

  try {
    const tokenSnaps = await Promise.all(
      targetedUids.map((uid) =>
        db.collection('users').doc(uid).collection('private').doc('pushTokens').get(),
      ),
    );

    const tokenToOwners = new Map<string, string[]>();
    for (let i = 0; i < targetedUids.length; i++) {
      const uid = targetedUids[i];
      const snap = tokenSnaps[i];
      if (!snap.exists) continue;
      const rawTokens = snap.data()?.tokens;
      if (!Array.isArray(rawTokens)) continue;
      for (const raw of rawTokens) {
        const token = typeof raw === 'string' ? raw.trim() : '';
        if (!token) continue;
        const owners = tokenToOwners.get(token) ?? [];
        if (!owners.includes(uid)) {
          owners.push(uid);
          tokenToOwners.set(token, owners);
        }
      }
    }

    const tokens = Array.from(tokenToOwners.keys());
    if (tokens.length === 0) {
      return {
        targetedUids,
        tokenCount: 0,
        successCount: 0,
        failureCount: 0,
        prunedTokens: [],
      };
    }

    const message = buildMulticastMessage(tokens, payload);
    const batchResult = await messaging.sendEachForMulticast(message);

    const prunedByUid = new Map<string, string[]>();
    const prunedTokens: string[] = [];

    batchResult.responses.forEach((resp, idx) => {
      if (resp.success) return;
      const code = resp.error?.code ?? '';
      if (!UNREGISTERED_ERROR_CODES.has(code)) return;
      const badToken = tokens[idx];
      if (!badToken) return;
      prunedTokens.push(badToken);
      for (const ownerUid of tokenToOwners.get(badToken) ?? []) {
        const list = prunedByUid.get(ownerUid) ?? [];
        list.push(badToken);
        prunedByUid.set(ownerUid, list);
      }
    });

    if (prunedByUid.size > 0) {
      await Promise.allSettled(
        Array.from(prunedByUid.entries()).map(([ownerUid, badList]) =>
          db
            .collection('users')
            .doc(ownerUid)
            .collection('private')
            .doc('pushTokens')
            .set(
              {
                tokens: FieldValue.arrayRemove(...badList),
                updatedAtEpochMs: Date.now(),
              },
              { merge: true },
            ),
        ),
      );
    }

    return {
      targetedUids,
      tokenCount: tokens.length,
      successCount: batchResult.successCount,
      failureCount: batchResult.failureCount,
      prunedTokens,
    };
  } catch (err) {
    console.warn('sendPushToUsers failed cleanly:', err);
    return {
      targetedUids,
      tokenCount: 0,
      successCount: 0,
      failureCount: 0,
      prunedTokens: [],
    };
  }
}
