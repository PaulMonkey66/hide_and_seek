import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it, vi } from 'vitest';
import type { HiderPrivateStateWire } from '../game/roundLogic';
import {
  HIDE_AND_SEEK_ALERT_CHANNEL_ID,
  sendPushToUsers,
} from '../notifications/sendPush';
import { evaluateSeekerZonePing } from './endgameLogic';

function makePrivateZone(
  overrides: Partial<HiderPrivateStateWire> = {},
): HiderPrivateStateWire {
  return {
    hiderUid: 'u_hider',
    chosenStationId: 'hub_lonsdale',
    chosenStationName: 'Lonsdale Quay',
    zoneCenterLat: 49.3105,
    zoneCenterLng: -123.0835,
    zoneRadiusMeters: 500,
    lockedAtEpochMs: 1_000_000,
    updatedAtEpochMs: 1_000_000,
    ...overrides,
  };
}

describe('Step 13 checkEndgame off-transit logic & FCM targeting', () => {
  it('does NOT trigger Endgame when Seeker passes through zone at SkyTrain speed (18 m/s)', () => {
    const start = evaluateSeekerZonePing({
      privateState: makePrivateZone(),
      seekerUid: 'u_seeker1',
      lat: 49.3106,
      lng: -123.0836,
      speedMps: 18.0,
      nowMs: 2_000_000,
    });
    expect(start.shouldTrigger).toBe(false);
    expect(start.reason).toBe('transit_speed');
    expect(start.updatedPrivateState.endgameTriggeredAtEpochMs).toBeUndefined();
    expect(start.updatedPrivateState.seekerDwellByUid).toBeUndefined();

    // Even after 25s, another high-speed transit ping inside zone never triggers.
    const repeat = evaluateSeekerZonePing({
      privateState: start.updatedPrivateState,
      seekerUid: 'u_seeker1',
      lat: 49.3109,
      lng: -123.0839,
      speedMps: 18.0,
      nowMs: 2_025_000,
    });
    expect(repeat.shouldTrigger).toBe(false);
    expect(repeat.reason).toBe('transit_speed');
  });

  it('does NOT trigger Endgame outside zone radius (1.2 m/s)', () => {
    // ~1.1 km north of Lonsdale Quay (> 500m radius)
    const outside = evaluateSeekerZonePing({
      privateState: makePrivateZone(),
      seekerUid: 'u_seeker1',
      lat: 49.3205,
      lng: -123.0835,
      speedMps: 1.2,
      nowMs: 2_000_000,
    });
    expect(outside.shouldTrigger).toBe(false);
    expect(outside.reason).toBe('outside_zone');
    expect(outside.distanceM).toBeGreaterThan(500);
  });

  it('rejects implied speed teleport spikes (> 2.5 m/s) even if speedMps=0', () => {
    const t0 = evaluateSeekerZonePing({
      privateState: makePrivateZone(),
      seekerUid: 'u_seeker1',
      lat: 49.3105,
      lng: -123.0835,
      speedMps: 0.5,
      nowMs: 2_000_000,
    });
    expect(t0.reason).toBe('dwell_started');

    // Jumped ~250m in 5 seconds (~50 m/s implied) with spoofed/missing speedMps=0
    const spike = evaluateSeekerZonePing({
      privateState: t0.updatedPrivateState,
      seekerUid: 'u_seeker1',
      lat: 49.31275,
      lng: -123.0835,
      speedMps: 0,
      nowMs: 2_005_000,
    });
    expect(spike.shouldTrigger).toBe(false);
    expect(spike.reason).toBe('transit_speed');
    expect(spike.effectiveSpeedMps).toBeGreaterThan(2.5);
    expect(spike.updatedPrivateState.seekerDwellByUid).toBeUndefined();
  });

  it('triggers Endgame strictly after >= 20s walking dwell inside zone', () => {
    const t0 = evaluateSeekerZonePing({
      privateState: makePrivateZone(),
      seekerUid: 'u_seeker1',
      lat: 49.3105,
      lng: -123.0835,
      speedMps: 1.2,
      nowMs: 2_000_000,
    });
    expect(t0.shouldTrigger).toBe(false);
    expect(t0.reason).toBe('dwell_started');

    // At 10s: dwelling, not triggered yet.
    const t10 = evaluateSeekerZonePing({
      privateState: t0.updatedPrivateState,
      seekerUid: 'u_seeker1',
      lat: 49.31055,
      lng: -123.08355,
      speedMps: 1.2,
      nowMs: 2_010_000,
    });
    expect(t10.shouldTrigger).toBe(false);
    expect(t10.reason).toBe('dwelling');
    expect(t10.dwellMs).toBe(10_000);

    // At 21s: triggered!
    const t21 = evaluateSeekerZonePing({
      privateState: t10.updatedPrivateState,
      seekerUid: 'u_seeker1',
      lat: 49.3106,
      lng: -123.0836,
      speedMps: 1.2,
      nowMs: 2_021_000,
    });
    expect(t21.shouldTrigger).toBe(true);
    expect(t21.reason).toBe('triggered');
    expect(t21.updatedPrivateState.endgameTriggeredAtEpochMs).toBe(2_021_000);
    expect(t21.updatedPrivateState.endgameTriggerSource).toBe('auto_gps');
    expect(t21.updatedPrivateState.endgameTriggeredBySeekerUid).toBe('u_seeker1');
    expect(t21.updatedPrivateState.seekerDwellByUid).toBeUndefined();
  });

  it('targets ONLY hiderUid FCM tokens, uses high-priority channel, and prunes dead tokens', async () => {
    const tokenStore: Record<string, string[]> = {
      u_hider: ['tok_hider_live', 'tok_hider_dead'],
      u_seeker: ['tok_seeker_secret_should_never_receive'],
    };
    const setSpy = vi.fn(async () => {});

    const fakeDb = {
      collection: (colName: string) => ({
        doc: (uid: string) => ({
          collection: (_sub: string) => ({
            doc: (_docId: string) => ({
              get: async () => {
                expect(colName).toBe('users');
                const tokens = tokenStore[uid];
                return {
                  exists: Array.isArray(tokens),
                  data: () => ({ tokens }),
                };
              },
              set: setSpy,
            }),
          }),
        }),
      }),
    };

    const sendEachForMulticast = vi.fn(async () => ({
      successCount: 1,
      failureCount: 1,
      responses: [
        { success: true },
        {
          success: false,
          error: { code: 'messaging/registration-token-not-registered' },
        },
      ],
    }));

    const result = await sendPushToUsers(
      ['u_hider'],
      {
        title: 'ENDGAME STARTED — FREEZE!',
        body: 'Seekers entered your zone.',
        data: { type: 'endgame', gameId: 'g_1', roundId: 'round_1' },
      },
      {
        db: fakeDb as never,
        messaging: { sendEachForMulticast } as never,
      },
    );

    expect(sendEachForMulticast).toHaveBeenCalledTimes(1);
    const sentMsg = (sendEachForMulticast.mock.calls[0] as unknown[])[0] as {
      tokens: string[];
      android: { priority: string; notification: { channelId: string } };
      data: Record<string, string>;
    };
    expect(sentMsg.tokens).toEqual(['tok_hider_live', 'tok_hider_dead']);
    expect(sentMsg.tokens).not.toContain('tok_seeker_secret_should_never_receive');
    expect(sentMsg.android.priority).toBe('high');
    expect(sentMsg.android.notification.channelId).toBe(
      HIDE_AND_SEEK_ALERT_CHANNEL_ID,
    );
    expect(result.prunedTokens).toEqual(['tok_hider_dead']);
    expect(setSpy).toHaveBeenCalledTimes(1);
  });

  it('protects users/{uid}/private/{docId} in firestore.rules strictly to owner uid', () => {
    const rulesPath = path.resolve(__dirname, '../../../firestore.rules');
    const rulesText = fs.readFileSync(rulesPath, 'utf8');
    expect(rulesText).toContain('match /private/{docId}');
    expect(rulesText).toContain(
      'allow read, write: if request.auth != null && request.auth.uid == uid;',
    );
  });
});
