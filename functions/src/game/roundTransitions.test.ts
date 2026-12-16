import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  applyBeginSeeking,
  applyDevClearHidingZone,
  applyDevExpireTimer,
  applyDevSetPhase,
  applyDevSwapHider,
  applyLockHidingZone,
  applyMarkFound,
  applyPauseRound,
  applyResumeRound,
  applySetStartStation,
  applyStartHiding,
  applyTriggerEndgame,
  applyTriggerPrivateEndgame,
  clearPrivateEndgameState,
  createInitialRoundDocs,
  defaultHidingDurationSec,
  defaultZoneRadiusMeters,
} from './roundLogic';

describe('roundLogic (Step 11)', () => {
  it('computes official metric and imperial zone radii & hiding durations', () => {
    expect(defaultZoneRadiusMeters('small', 'metric')).toBe(500);
    expect(defaultZoneRadiusMeters('medium', 'metric')).toBe(500);
    expect(defaultZoneRadiusMeters('large', 'metric')).toBe(1000);
    expect(defaultZoneRadiusMeters('small', 'imperial')).toBe(402);
    expect(defaultZoneRadiusMeters('large', 'imperial')).toBe(805);

    expect(defaultHidingDurationSec('small')).toBe(1800);
    expect(defaultHidingDurationSec('medium')).toBe(3600);
    expect(defaultHidingDurationSec('large')).toBe(10800);
  });

  it('keeps hiding station coordinates strictly inside hiderPrivate', () => {
    const { roundDoc, hiderPrivateDoc } = createInitialRoundDocs({
      roundNumber: 1,
      hiderUid: 'u_hider',
      seekerUids: ['u_seeker1'],
      scale: 'small',
      unitSystem: 'metric',
      nowMs: 1_000_000,
    });

    const hiding = applyStartHiding(roundDoc, {
      nowMs: 1_060_000,
      durationSec: 60,
    });

    const locked = applyLockHidingZone(hiding, hiderPrivateDoc, {
      stationId: 'hub_lonsdale_quay',
      stationName: 'Lonsdale Quay',
      lat: 49.3105,
      lng: -123.0835,
      nowMs: 1_090_000,
    });

    expect(locked.round.hidingZoneLocked).toBe(true);
    expect((locked.round as unknown as Record<string, unknown>).chosenStationId).toBeUndefined();
    expect((locked.round as unknown as Record<string, unknown>).chosenStationName).toBeUndefined();
    expect((locked.round as unknown as Record<string, unknown>).zoneCenterLat).toBeUndefined();

    expect(locked.privateState.chosenStationId).toBe('hub_lonsdale_quay');
    expect(locked.privateState.chosenStationName).toBe('Lonsdale Quay');
    expect(locked.privateState.zoneCenterLat).toBe(49.3105);
    expect(locked.privateState.zoneCenterLng).toBe(-123.0835);
    expect(locked.privateState.zoneRadiusMeters).toBe(500);
  });

  it('accumulates totalPausedSec during hiding without inflating seekingPausedSec', () => {
    const { roundDoc } = createInitialRoundDocs({
      roundNumber: 1,
      hiderUid: 'u_hider',
      seekerUids: ['u_seeker1'],
      scale: 'small',
      unitSystem: 'metric',
      nowMs: 1_000_000,
    });

    const withStart = applySetStartStation(roundDoc, {
      stationId: 'hub_waterfront',
      stationName: 'Waterfront Station',
      nowMs: 1_010_000,
    });
    expect(withStart.startStationName).toBe('Waterfront Station');

    const hiding = applyStartHiding(withStart, {
      nowMs: 1_020_000,
      durationSec: 1800,
    });
    expect(hiding.timers.hidingEndsAtEpochMs).toBe(1_020_000 + 1_800_000);

    const paused = applyPauseRound(hiding, { nowMs: 1_100_000 });
    expect(paused.timers.pausedAtEpochMs).toBe(1_100_000);

    // Paused for 45 seconds.
    const resumed = applyResumeRound(paused, { nowMs: 1_145_000 });
    expect(resumed.timers.pausedAtEpochMs).toBeUndefined();
    expect(resumed.timers.totalPausedSec).toBe(45);
    expect(resumed.timers.seekingPausedSec).toBe(0);
    expect(resumed.timers.hidingEndsAtEpochMs).toBe(1_020_000 + 1_800_000 + 45_000);
  });

  it('runs full seeking -> pause -> resume -> endgame -> found with exact hiding clock', () => {
    const { roundDoc, hiderPrivateDoc } = createInitialRoundDocs({
      roundNumber: 1,
      hiderUid: 'u_hider',
      seekerUids: ['u_seeker1', 'u_seeker2'],
      scale: 'large',
      unitSystem: 'metric',
      nowMs: 1_000_000,
    });

    let round = applyStartHiding(roundDoc, { nowMs: 1_010_000, durationSec: 60 });
    const locked = applyLockHidingZone(round, hiderPrivateDoc, {
      stationId: 'hub_commercial',
      stationName: 'Commercial-Broadway',
      lat: 49.2625,
      lng: -123.0692,
      nowMs: 1_030_000,
    });
    round = applyBeginSeeking(locked.round, { nowMs: 1_070_000 });
    expect(round.phase).toBe('seeking');
    expect(round.timers.seekingStartedAtEpochMs).toBe(1_070_000);

    // Pause for 120 seconds (2 min) during seeking.
    round = applyPauseRound(round, { nowMs: 1_270_000 });
    round = applyResumeRound(round, { nowMs: 1_390_000 });
    expect(round.timers.totalPausedSec).toBe(120);
    expect(round.timers.seekingPausedSec).toBe(120);

    // Enter endgame at 1,500,000, mark found at 1,670,000 -> total wall 600s minus 120s pause = 480s.
    round = applyTriggerEndgame(round, { nowMs: 1_500_000 });
    expect(round.phase).toBe('endgame');

    round = applyMarkFound(round, { nowMs: 1_670_000 });
    expect(round.phase).toBe('found');
    expect(round.finalRawHidingSec).toBe(480);
  });

  it('rejects beginSeeking when hidingZoneLocked is false', () => {
    const { roundDoc } = createInitialRoundDocs({
      roundNumber: 1,
      hiderUid: 'u_hider',
      seekerUids: ['u_seeker1'],
      scale: 'small',
      unitSystem: 'metric',
      nowMs: 1_000_000,
    });
    const hiding = applyStartHiding(roundDoc, { nowMs: 1_010_000, durationSec: 60 });
    expect(() => applyBeginSeeking(hiding, { nowMs: 1_070_000 })).toThrow();
  });

  it('restricts Firestore rounds/hiderPrivate reads to hiderUid and denies client writes', () => {
    const rulesPath = path.resolve(__dirname, '../../../firestore.rules');
    const rulesText = fs.readFileSync(rulesPath, 'utf8');
    expect(rulesText).toContain('match /rounds/{roundId}');
    expect(rulesText).toContain('request.auth.uid in get(/databases/$(database)/documents/games/$(gameId)).data.playerUids');
    expect(rulesText).toContain('get(/databases/$(database)/documents/games/$(gameId)/rounds/$(roundId)).data.hiderUid == request.auth.uid');
    expect(rulesText).toContain('currentHiderUid == request.auth.uid');
    expect(rulesText).toContain('allow write: if false;');
  });

  it('supports dev phase rewind/jump, expire timer, clear zone, and role swap', () => {
    const { roundDoc, hiderPrivateDoc } = createInitialRoundDocs({
      roundNumber: 1,
      hiderUid: 'u_host',
      seekerUids: ['u_guest'],
      scale: 'small',
      unitSystem: 'metric',
      nowMs: 1_000_000,
    });

    const locked = applyLockHidingZone(roundDoc, hiderPrivateDoc, {
      stationId: 'hub_lonsdale',
      stationName: 'Lonsdale Quay',
      lat: 49.3105,
      lng: -123.0835,
      nowMs: 1_005_000,
    });

    const endgame = applyDevSetPhase(locked.round, {
      targetPhase: 'endgame',
      nowMs: 1_010_000,
    });
    expect(endgame.phase).toBe('endgame');
    expect(endgame.timers.endgameStartedAtEpochMs).toBe(1_010_000);

    // Jump backward to Hiding and expire timer immediately.
    const rewound = applyDevSetPhase(endgame, {
      targetPhase: 'hiding',
      nowMs: 1_020_000,
      durationSec: 60,
    });
    expect(rewound.phase).toBe('hiding');
    expect(rewound.timers.endgameStartedAtEpochMs).toBeUndefined();
    const expired = applyDevExpireTimer(rewound, { nowMs: 1_025_000 });
    expect(expired.timers.hidingEndsAtEpochMs).toBe(1_024_000);

    // Swap Hider -> Guest & clear zone.
    const swapped = applyDevSwapHider(expired, locked.privateState, {
      newHiderUid: 'u_guest',
      allPlayerUids: ['u_host', 'u_guest'],
      nowMs: 1_030_000,
    });
    expect(swapped.round.hiderUid).toBe('u_guest');
    expect(swapped.round.seekerUids).toEqual(['u_host']);
    expect(swapped.privateState.hiderUid).toBe('u_guest');

    const cleared = applyDevClearHidingZone(
      swapped.round,
      swapped.privateState,
      { nowMs: 1_035_000 },
    );
    expect(cleared.round.hidingZoneLocked).toBe(false);
    expect(cleared.privateState.chosenStationId).toBeUndefined();
  });

  it('activates private Endgame strictly on hiderPrivate while keeping public round phase seeking', () => {
    const { roundDoc, hiderPrivateDoc } = createInitialRoundDocs({
      roundNumber: 1,
      hiderUid: 'u_hider',
      seekerUids: ['u_seeker1'],
      scale: 'small',
      unitSystem: 'metric',
      nowMs: 1_000_000,
    });
    const hiding = applyStartHiding(roundDoc, { nowMs: 1_010_000, durationSec: 60 });
    const locked = applyLockHidingZone(hiding, hiderPrivateDoc, {
      stationId: 'hub_lonsdale',
      stationName: 'Lonsdale Quay',
      lat: 49.3105,
      lng: -123.0835,
      nowMs: 1_020_000,
    });
    const seeking = applyBeginSeeking(locked.round, { nowMs: 1_030_000 });

    const privEnd = applyTriggerPrivateEndgame(seeking, locked.privateState, {
      nowMs: 1_050_000,
      source: 'manual',
    });
    expect(privEnd.round.phase).toBe('seeking');
    expect(privEnd.privateState.endgameTriggeredAtEpochMs).toBe(1_050_000);
    expect(privEnd.privateState.endgameTriggerSource).toBe('manual');

    const cleared = clearPrivateEndgameState(privEnd.privateState, 1_060_000);
    expect(cleared.endgameTriggeredAtEpochMs).toBeUndefined();
    expect(cleared.endgameTriggerSource).toBeUndefined();
  });
});
