import { describe, expect, it } from 'vitest';
import {
  ROOM_CODE_ALPHABET,
  assignHider,
  buildImmutableSnapshotJson,
  generateRoomCode,
  normalizeRoomCode,
  randomizeRolesAndOrder,
  sanitizeAnsweringPolicy,
  validateStartRoundPlayers,
  type GamePlayerWire,
} from './gameLobbyLogic';

const samplePlayers: GamePlayerWire[] = [
  { uid: 'u1', displayName: 'Scott', role: 'hider', joinedAtEpochMs: 1 },
  { uid: 'u2', displayName: 'Sarah', role: 'seeker', joinedAtEpochMs: 2 },
  { uid: 'u3', displayName: 'Alex', role: 'seeker', joinedAtEpochMs: 3 },
];

describe('gameLobbyLogic', () => {
  it('generates 6-char unambiguous room codes and validates input', () => {
    const code = generateRoomCode();
    expect(code).toHaveLength(6);
    for (const ch of code) {
      expect(ROOM_CODE_ALPHABET.includes(ch)).toBe(true);
    }
    expect(normalizeRoomCode(' ab-3x 9k ')).toBe('AB3X9K');
    expect(() => normalizeRoomCode('ABC')).toThrow();
  });

  it('enforces 2–4 players with exactly 1 Hider and 1–3 Seekers', () => {
    expect(() =>
      validateStartRoundPlayers([samplePlayers[0]]),
    ).toThrow();
    expect(() =>
      validateStartRoundPlayers([
        ...samplePlayers,
        { uid: 'u4', displayName: 'Ben', role: 'seeker', joinedAtEpochMs: 4 },
        { uid: 'u5', displayName: 'Sam', role: 'seeker', joinedAtEpochMs: 5 },
      ]),
    ).toThrow();
    expect(() =>
      validateStartRoundPlayers([
        samplePlayers[0],
        { ...samplePlayers[1], role: 'hider' },
      ]),
    ).toThrow();

    expect(() =>
      validateStartRoundPlayers(samplePlayers.slice(0, 2)),
    ).not.toThrow();
    expect(() =>
      validateStartRoundPlayers([
        ...samplePlayers,
        { uid: 'u4', displayName: 'Adam', role: 'seeker', joinedAtEpochMs: 4 },
      ]),
    ).not.toThrow();
    expect(() =>
      validateStartRoundPlayers([samplePlayers[0]], { allowSoloDev: true }),
    ).not.toThrow();
  });

  it('forces Photos category override to manual unconditionally', () => {
    const policy = sanitizeAnsweringPolicy({
      defaultMode: 'auto_send',
      autoSendGraceSec: 45,
      categoryOverrides: {
        radar: 'auto_suggest',
        photo: 'auto_send',
      },
    });

    expect(policy.defaultMode).toBe('auto_send');
    expect(policy.autoSendGraceSec).toBe(45);
    expect(policy.categoryOverrides.radar).toBe('auto_suggest');
    expect(policy.categoryOverrides.photo).toBe('manual');
  });

  it('reassigns Hider and randomizes rotation cleanly', () => {
    const swapped = assignHider(samplePlayers, 'u2');
    expect(swapped.find((p) => p.uid === 'u2')?.role).toBe('hider');
    expect(swapped.filter((p) => p.role === 'seeker')).toHaveLength(2);

    const randomized = randomizeRolesAndOrder(samplePlayers, () => 0.99);
    expect(randomized.rotationOrder).toHaveLength(3);
    expect(
      randomized.players.find((p) => p.uid === randomized.currentHiderUid)?.role,
    ).toBe('hider');
    validateStartRoundPlayers(randomized.players);
  });

  it('produces an immutable snapshot isolated from source mutations', () => {
    const source = {
      id: 'pack_1',
      name: 'North Shore Only',
      selectedMunicipalityIds: ['muni_north_vancouver'],
      nested: { optional: undefined, active: true },
    };

    const snapshot = buildImmutableSnapshotJson(source);
    source.name = 'Mutated Pack';
    source.selectedMunicipalityIds.push('muni_vancouver');

    expect(snapshot.name).toBe('North Shore Only');
    expect(snapshot.selectedMunicipalityIds).toEqual(['muni_north_vancouver']);
    expect('optional' in snapshot.nested).toBe(false);
  });
});
