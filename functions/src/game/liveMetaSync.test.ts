import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { buildLiveMetaPayload } from './liveMetaSync';

describe('liveMetaSync & database.rules.json (Step 12)', () => {
  it('builds valid RTDB liveMeta payload with player membership booleans', () => {
    const payload = buildLiveMetaPayload({
      hostUid: 'u_host',
      hiderUid: 'u_hider',
      playerUids: ['u_host', 'u_hider', ''],
    });
    expect(payload.hostUid).toBe('u_host');
    expect(payload.hiderUid).toBe('u_hider');
    expect(payload.trackerReversed).toBe(false);
    expect(payload.players).toEqual({
      u_host: true,
      u_hider: true,
    });
  });

  it('enforces anti-spoiler RTDB rules on hiderPrivate, liveMeta, and transitCache', () => {
    const rulesPath = path.resolve(__dirname, '../../../database.rules.json');
    const raw = fs.readFileSync(rulesPath, 'utf8');
    const parsed = JSON.parse(raw) as Record<string, any>;
    const rules = parsed.rules;

    expect(rules.liveMeta.$gameId['.write']).toBe(false);
    expect(rules.transitCache['.write']).toBe(false);
    expect(rules.$other['.read']).toBe(false);
    expect(rules.$other['.write']).toBe(false);

    const hiderLocRule = rules.liveLocations.$gameId.hiderPrivate.$uid;
    expect(hiderLocRule['.read']).toContain("child('trackerReversed').val() === true");
    expect(hiderLocRule['.read']).toContain('auth.uid === $uid');
    expect(hiderLocRule['.write']).toContain("child('hiderUid').val() === auth.uid");

    const hiderBreadRule =
      rules.liveBreadcrumbs.$gameId.$roundId.hiderPrivate.$uid;
    expect(hiderBreadRule['.read']).toContain("child('trackerReversed').val() === true");
    expect(hiderBreadRule['.write']).toContain("child('hiderUid').val() === auth.uid");

    const seekersParentRule = rules.liveLocations.$gameId.seekers['.read'];
    expect(seekersParentRule).toContain("child('players').child(auth.uid).val() === true");
    expect(rules.liveLocations.$gameId.hiderPrivate['.read']).toBeUndefined();
    expect(rules.liveBreadcrumbs.$gameId.$roundId.seekers['.read']).toContain("child('players').child(auth.uid).val() === true");

    const seekerLocRule = rules.liveLocations.$gameId.seekers.$uid;
    expect(seekerLocRule['.read']).toContain("child('players').child(auth.uid).val() === true");
    expect(seekerLocRule['.write']).toContain('auth.uid === $uid');
  });
});
