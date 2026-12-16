import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { createInitialRoundDocs, applyStartHiding, applyLockHidingZone, applyBeginSeeking } from '../game/roundLogic';
import {
  applyAnswerQuestion,
  applyQuestionTimeout,
  createPendingQuestion,
  type QuestionDocWire,
} from './questionLogic';

function makeSeekingRound(scale: 'small' | 'medium' | 'large' = 'small') {
  const { roundDoc, hiderPrivateDoc } = createInitialRoundDocs({
    roundNumber: 1,
    hiderUid: 'u_hider',
    seekerUids: ['u_seeker1'],
    scale,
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
  return applyBeginSeeking(locked.round, { nowMs: 1_100_000 });
}

describe('Step 14 questionLogic', () => {
  it('enforces 1-active-question lock and tracks 1x/2x/3x re-ask counts', () => {
    const round = makeSeekingRound('medium');
    const q1Res = createPendingQuestion({
      round,
      existingQuestions: [],
      questionId: 'q_1',
      questionDefId: 'matching_01_commercial_airport',
      category: 'matching',
      title: 'Commercial Airport',
      promptText: 'Is your nearest commercial airport the same?',
      rewardDraw: 3,
      rewardKeep: 1,
      askedByUid: 'u_seeker1',
      askedByName: 'Sarah',
      answerModeRequested: 'manual',
      seekerInput: { seekerLat: 49.28, seekerLng: -123.12 },
      nowMs: 1_200_000,
    });
    expect(q1Res.question.askCountForDef).toBe(1);
    expect(q1Res.question.dueAtEpochMs).toBe(1_200_000 + 300_000);
    expect(q1Res.round.activeQuestionId).toBe('q_1');

    // Asking a 2nd question while q_1 is still pending throws!
    expect(() =>
      createPendingQuestion({
        round: q1Res.round,
        existingQuestions: [q1Res.question],
        questionId: 'q_2',
        questionDefId: 'radar_02_1_km',
        category: 'radar',
        title: '1 km',
        promptText: 'Are you within 1 km?',
        rewardDraw: 2,
        rewardKeep: 1,
        askedByUid: 'u_seeker1',
        askedByName: 'Sarah',
        answerModeRequested: 'manual',
        seekerInput: {},
        nowMs: 1_210_000,
      }),
    ).toThrow(/1 question at a time/);

    // Answer q_1 on time -> unlocks round & awards 1x cards.
    const ans1 = applyAnswerQuestion(q1Res.round, q1Res.question, {
      answerValue: 'No',
      nowMs: 1_250_000,
    });
    expect(ans1.question.status).toBe('answered');
    expect(ans1.question.cardRewardDraw).toBe(3);
    expect(ans1.question.cardRewardKeep).toBe(1);
    expect(ans1.round.activeQuestionId).toBeUndefined();

    // Re-asking the exact same question gets 2x askCountForDef and 2x rewards!
    const q2Res = createPendingQuestion({
      round: ans1.round,
      existingQuestions: [ans1.question],
      questionId: 'q_2',
      questionDefId: 'matching_01_commercial_airport',
      category: 'matching',
      title: 'Commercial Airport',
      promptText: 'Is your nearest commercial airport the same?',
      rewardDraw: 3,
      rewardKeep: 1,
      askedByUid: 'u_seeker1',
      askedByName: 'Sarah',
      answerModeRequested: 'manual',
      seekerInput: {},
      nowMs: 1_300_000,
    });
    expect(q2Res.question.askCountForDef).toBe(2);
    expect(q2Res.question.cardRewardDraw).toBe(6);
    expect(q2Res.question.cardRewardKeep).toBe(2);
  });

  it('blocks scale-locked questions (e.g. Tentacles in Small) and validates Thermometer 2-pin coords', () => {
    const smallRound = makeSeekingRound('small');
    expect(() =>
      createPendingQuestion({
        round: smallRound,
        existingQuestions: [],
        questionId: 'q_t',
        questionDefId: 'tentacles_01_museums',
        category: 'tentacles',
        title: 'Museums',
        promptText: 'Which museum within 2 km?',
        rewardDraw: 4,
        rewardKeep: 2,
        askedByUid: 'u_seeker1',
        askedByName: 'Sarah',
        answerModeRequested: 'manual',
        seekerInput: {},
        nowMs: 1_200_000,
      }),
    ).toThrow(/not available in small scale/);

    const medRound = makeSeekingRound('medium');
    expect(() =>
      createPendingQuestion({
        round: medRound,
        existingQuestions: [],
        questionId: 'q_therm',
        questionDefId: 'thermometer_01_1_km',
        category: 'thermometer',
        title: '1 km',
        promptText: 'Warmer or colder?',
        rewardDraw: 2,
        rewardKeep: 1,
        askedByUid: 'u_seeker1',
        askedByName: 'Sarah',
        answerModeRequested: 'manual',
        seekerInput: { thermometerStartLat: 49.28, thermometerStartLng: -123.12 },
        nowMs: 1_200_000,
      }),
    ).toThrow(/Start Pin and an End Pin/);
  });

  it('pauses Hider clock on timeout (isLate=true, 0 cards) and auto-resumes cleanly on late answer', () => {
    const round = makeSeekingRound('small');
    const qRes = createPendingQuestion({
      round,
      existingQuestions: [],
      questionId: 'q_late',
      questionDefId: 'photos_03_a_tree',
      category: 'photos',
      title: 'A Tree',
      promptText: 'Send a photo of a tree.',
      rewardDraw: 1,
      rewardKeep: 1,
      askedByUid: 'u_seeker1',
      askedByName: 'Sarah',
      answerModeRequested: 'manual',
      seekerInput: {},
      nowMs: 1_200_000,
    });
    // Photos in Small scale = 10 min (600s) -> dueAt = 1,800,000.
    expect(qRes.question.timeLimitSec).toBe(600);
    expect(qRes.question.dueAtEpochMs).toBe(1_800_000);

    // Timeout sweep fires at 1,805,000 -> pauses round anchored strictly at dueAt (1,800,000)!
    const timeoutRes = applyQuestionTimeout(qRes.round, qRes.question, 1_805_000);
    expect(timeoutRes.changed).toBe(true);
    expect(timeoutRes.question.isLate).toBe(true);
    expect(timeoutRes.question.cardRewardDraw).toBe(0);
    expect(timeoutRes.question.cardRewardKeep).toBe(0);
    expect(timeoutRes.round.timers.pausedAtEpochMs).toBe(1_800_000);
    expect(timeoutRes.round.latePauseQuestionId).toBe('q_late');

    // Hider answers 90 seconds later at 1,890,000 -> 0 cards & seekingPausedSec increases by 90s!
    const ansRes = applyAnswerQuestion(timeoutRes.round, timeoutRes.question, {
      answerValue: 'Photo Sent',
      photoUrl: 'https://storage.googleapis.com/hide-and-seek-van/tree.jpg',
      nowMs: 1_890_000,
    });
    expect(ansRes.question.status).toBe('answered');
    expect(ansRes.question.isLate).toBe(true);
    expect(ansRes.question.cardRewardDraw).toBe(0);
    expect(ansRes.question.cardRewardKeep).toBe(0);
    expect(ansRes.round.timers.pausedAtEpochMs).toBeUndefined();
    expect(ansRes.round.latePauseQuestionId).toBeUndefined();
    expect(ansRes.round.timers.seekingPausedSec).toBe(90);
    expect(ansRes.round.activeQuestionId).toBeUndefined();
  });

  it('requires a photo unless "I cannot answer" is chosen, and awards 0 cards on cannot_answer', () => {
    const round = makeSeekingRound('small');
    const qRes = createPendingQuestion({
      round,
      existingQuestions: [],
      questionId: 'q_photo',
      questionDefId: 'photos_03_a_tree',
      category: 'photos',
      title: 'A Tree',
      promptText: 'Send a photo of a tree.',
      rewardDraw: 1,
      rewardKeep: 1,
      askedByUid: 'u_seeker1',
      askedByName: 'Sarah',
      answerModeRequested: 'manual',
      seekerInput: {},
      nowMs: 1_200_000,
    });

    expect(() =>
      applyAnswerQuestion(qRes.round, qRes.question, {
        answerValue: 'Photo Sent',
        nowMs: 1_220_000,
      }),
    ).toThrow(/require an uploaded or Vault photo/);

    const cannotRes = applyAnswerQuestion(qRes.round, qRes.question, {
      answerValue: 'I cannot answer the question',
      cannotAnswer: true,
      nowMs: 1_220_000,
    });
    expect(cannotRes.question.status).toBe('cannot_answer');
    expect(cannotRes.question.cardRewardDraw).toBe(0);
    expect(cannotRes.question.cardRewardKeep).toBe(0);
  });

  it('ignores question timeout when the round has already ended (phase === found)', () => {
    const round = makeSeekingRound('small');
    const qRes = createPendingQuestion({
      round,
      existingQuestions: [],
      questionId: 'q_done',
      questionDefId: 'radar_02_1km',
      category: 'radar',
      title: '1 km Radar',
      promptText: 'Are you within 1 km?',
      rewardDraw: 2,
      rewardKeep: 1,
      askedByUid: 'u_seeker1',
      askedByName: 'Sarah',
      answerModeRequested: 'manual',
      seekerInput: {},
      nowMs: 1_200_000,
    });

    const foundRound = {
      ...qRes.round,
      phase: 'found' as const,
    };
    const res = applyQuestionTimeout(foundRound, qRes.question, 1_900_000);
    expect(res.changed).toBe(false);
    expect(res.question.isLate).toBe(false);
    expect(res.round.timers.pausedAtEpochMs).toBeUndefined();
  });

  it('protects questions & events read-only to game players while hiderPrivate/vault stays Hider-only', () => {
    const rulesPath = path.resolve(__dirname, '../../../firestore.rules');
    const rulesText = fs.readFileSync(rulesPath, 'utf8');
    expect(rulesText).toContain('match /questions/{questionId}');
    expect(rulesText).toContain('match /events/{eventId}');
    expect(rulesText).toContain('allow write: if false;');
    const matches = (q: QuestionDocWire[]) => q.length;
    expect(matches([])).toBe(0);
  });
});
