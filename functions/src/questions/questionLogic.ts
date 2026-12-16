import type { GameScaleWire } from '../game/gameLobbyLogic';
import {
  applyResumeRound,
  stripUndefined,
  type RoundDocWire,
} from '../game/roundLogic';
import { haversineMeters } from '../location/endgameLogic';

export type QuestionCategoryWire =
  | 'matching'
  | 'measuring'
  | 'thermometer'
  | 'radar'
  | 'tentacles'
  | 'photos';

export type QuestionStatusWire =
  | 'pending'
  | 'answered'
  | 'cannot_answer'
  | 'timed_out'
  | 'vetoed'
  | 'cancelled';

export interface QuestionSeekerInputWire {
  seekerLat?: number;
  seekerLng?: number;
  thermometerStartLat?: number;
  thermometerStartLng?: number;
  thermometerStartAtEpochMs?: number;
  thermometerEndLat?: number;
  thermometerEndLng?: number;
  thermometerTraveledMeters?: number;
  customDistanceValue?: number;
  customDistanceUnit?: string;
  transitLinePhotoUrl?: string;
  clarificationNote?: string;
}

export interface QuestionDocWire {
  questionId: string;
  roundId: string;
  questionDefId: string;
  category: QuestionCategoryWire;
  title: string;
  promptText: string;
  askCountForDef: number;
  status: QuestionStatusWire;
  answerModeRequested: string;
  effectiveAnswerMode?: string;
  answeredByMode?: string;
  targetGeometry?: Record<string, unknown>;
  askedByUid: string;
  askedByName: string;
  askedAtEpochMs: number;
  timeLimitSec: number;
  dueAtEpochMs: number;
  rewardDraw: number;
  rewardKeep: number;
  seekerInput: QuestionSeekerInputWire;
  answeredAtEpochMs?: number;
  answerValue?: string;
  answerNote?: string;
  photoUrl?: string;
  fromVaultId?: string;
  isLate: boolean;
  latePauseStartedAtEpochMs?: number;
  cardRewardDraw: number;
  cardRewardKeep: number;
  updatedAtEpochMs: number;
}

export interface VaultPhotoWire {
  vaultId: string;
  label: string;
  questionDefId?: string;
  photoUrl: string;
  storagePath: string;
  capturedAtEpochMs: number;
}

const VALID_CATEGORIES = new Set<QuestionCategoryWire>([
  'matching',
  'measuring',
  'thermometer',
  'radar',
  'tentacles',
  'photos',
]);

const MEDIUM_AND_LARGE_ONLY_IDS = new Set<string>([
  'thermometer_03_15_km',
  'photos_10_restaurant_interior',
  'photos_11_park',
  'photos_12_grocery_store_aisle',
  'photos_13_place_of_worship',
  'photos_14_train_platform',
  'photos_15_mile_1_km_of_streets_traced',
]);

const LARGE_ONLY_IDS = new Set<string>([
  'thermometer_04_75_km',
  'matching_16_1st_admin_division',
  'matching_17_2nd_admin_division',
  'matching_18_3rd_admin_division',
  'matching_19_4th_admin_division',
  'matching_20_mountain',
  'measuring_16_mountain',
  'measuring_17_landmass',
  'measuring_18_park',
  'measuring_19_amusement_park',
  'measuring_20_zoo',
  'photos_16_tallest_mountain_visible_from_transit_station',
  'photos_17_biggest_body_of_water_in_your_zone',
  'photos_18_five_buildings',
]);

export function parseQuestionCategory(raw: unknown): QuestionCategoryWire {
  const s = String(raw ?? '').trim() as QuestionCategoryWire;
  if (!VALID_CATEGORIES.has(s)) {
    throw new Error(`Invalid question category: ${raw}`);
  }
  return s;
}

/** Counts prior asks of [questionDefId] (excluding vetoed) + 1 for multiplier tracking. */
export function computeAskCountForDef(
  existing: QuestionDocWire[],
  questionDefId: string,
): number {
  const prior = existing.filter(
    (q) => q.questionDefId === questionDefId && q.status !== 'vetoed',
  ).length;
  return prior + 1;
}

/** Official time limit in seconds: 5m normal, 10m S/M Photos, 20m Large Photos. */
export function defaultQuestionTimeLimitSec(
  category: QuestionCategoryWire,
  scale: GameScaleWire,
): number {
  if (category === 'photos') {
    return scale === 'large' ? 1200 : 600;
  }
  return 300;
}

/** Validates official scale availability rules across all 80 questions. */
export function isQuestionAvailableInScale(params: {
  category: QuestionCategoryWire;
  questionDefId: string;
  scale: GameScaleWire;
}): boolean {
  const { category, questionDefId, scale } = params;
  if (category === 'tentacles' && scale === 'small') {
    return false;
  }
  if (LARGE_ONLY_IDS.has(questionDefId) && scale !== 'large') {
    return false;
  }
  if (MEDIUM_AND_LARGE_ONLY_IDS.has(questionDefId) && scale === 'small') {
    return false;
  }
  return true;
}

export interface CreatePendingQuestionParams {
  round: RoundDocWire;
  existingQuestions: QuestionDocWire[];
  questionId: string;
  questionDefId: string;
  category: QuestionCategoryWire;
  title: string;
  promptText: string;
  rewardDraw: number;
  rewardKeep: number;
  askedByUid: string;
  askedByName: string;
  answerModeRequested: string;
  seekerInput: QuestionSeekerInputWire;
  nowMs: number;
  devTimeLimitSec?: number;
  isDevMode?: boolean;
}

/**
 * Validates and creates a new `pending` question, enforcing:
 * - Seeking phase & unpaused clock
 * - Strict 1-active-question-at-a-time rule
 * - Scale availability (`Tentacles` blocked in Small, etc.)
 * - Thermometer 2-pin coords & Custom Radar positive distance
 * - Server-anchored `dueAtEpochMs` & `1× / 2× / 3×` re-ask count
 */
export function createPendingQuestion(
  params: CreatePendingQuestionParams,
): { round: RoundDocWire; question: QuestionDocWire } {
  const { round, existingQuestions, nowMs } = params;

  if (round.phase !== 'seeking') {
    throw new Error('Questions can only be asked during the Seeking phase.');
  }
  if (round.timers.pausedAtEpochMs != null) {
    throw new Error('Cannot ask a question while the round clock is paused.');
  }

  const hasPending = existingQuestions.some((q) => q.status === 'pending');
  if (hasPending) {
    throw new Error(
      '1 question at a time: wait for the current question to be answered.',
    );
  }

  const questionDefId = params.questionDefId.trim();
  const title = params.title.trim();
  const promptText = params.promptText.trim();
  if (!questionDefId || !title || !promptText) {
    throw new Error('questionDefId, title, and promptText are required.');
  }

  if (
    !isQuestionAvailableInScale({
      category: params.category,
      questionDefId,
      scale: round.scale,
    })
  ) {
    throw new Error(
      `"${title}" is not available in ${round.scale} scale games.`,
    );
  }

  const input: QuestionSeekerInputWire = { ...params.seekerInput };
  if (params.category === 'thermometer') {
    if (
      !Number.isFinite(input.thermometerStartLat) ||
      !Number.isFinite(input.thermometerStartLng) ||
      !Number.isFinite(input.thermometerEndLat) ||
      !Number.isFinite(input.thermometerEndLng)
    ) {
      throw new Error(
        'Thermometer questions require both a Start Pin and an End Pin.',
      );
    }
    const measuredM = haversineMeters(
      input.thermometerStartLat!,
      input.thermometerStartLng!,
      input.thermometerEndLat!,
      input.thermometerEndLng!,
    );
    if (
      !Number.isFinite(input.thermometerTraveledMeters) ||
      (input.thermometerTraveledMeters ?? 0) <= 0
    ) {
      input.thermometerTraveledMeters = Math.round(measuredM);
    }
  }

  if (questionDefId === 'radar_10_choose_custom') {
    if (
      !Number.isFinite(input.customDistanceValue) ||
      (input.customDistanceValue ?? 0) <= 0
    ) {
      throw new Error('Custom Radar requires a positive distance value.');
    }
  }

  const askCountForDef = computeAskCountForDef(existingQuestions, questionDefId);
  const baseLimit = defaultQuestionTimeLimitSec(params.category, round.scale);
  const timeLimitSec =
    params.isDevMode === true &&
    typeof params.devTimeLimitSec === 'number' &&
    Number.isFinite(params.devTimeLimitSec)
      ? Math.min(300, Math.max(10, Math.round(params.devTimeLimitSec)))
      : baseLimit;

  const rewardDraw = Math.max(0, Math.round(params.rewardDraw));
  const rewardKeep = Math.max(0, Math.round(params.rewardKeep));
  const dueAtEpochMs = nowMs + timeLimitSec * 1000;

  const question: QuestionDocWire = stripUndefined({
    questionId: params.questionId,
    roundId: round.roundId,
    questionDefId,
    category: params.category,
    title,
    promptText,
    askCountForDef,
    status: 'pending',
    answerModeRequested: params.answerModeRequested || 'manual',
    askedByUid: params.askedByUid,
    askedByName: params.askedByName,
    askedAtEpochMs: nowMs,
    timeLimitSec,
    dueAtEpochMs,
    rewardDraw,
    rewardKeep,
    seekerInput: stripUndefined(input),
    isLate: false,
    cardRewardDraw: rewardDraw * askCountForDef,
    cardRewardKeep: rewardKeep * askCountForDef,
    updatedAtEpochMs: nowMs,
  });

  const nextRound: RoundDocWire = stripUndefined({
    ...round,
    activeQuestionId: params.questionId,
    updatedAtEpochMs: nowMs,
  });

  return { round: nextRound, question };
}

/**
 * Flags a pending question as overdue (`isLate = true`, `cardReward = 0`) and
 * pauses the Hider's clock at `dueAtEpochMs` until answered.
 */
export function applyQuestionTimeout(
  round: RoundDocWire,
  question: QuestionDocWire,
  nowMs: number,
): { changed: boolean; round: RoundDocWire; question: QuestionDocWire } {
  if (
    (round.phase !== 'seeking' && round.phase !== 'endgame') ||
    question.status !== 'pending' ||
    nowMs < question.dueAtEpochMs ||
    question.isLate
  ) {
    return { changed: false, round, question };
  }

  const pauseAnchor = round.timers.pausedAtEpochMs ?? question.dueAtEpochMs;
  const nextQuestion: QuestionDocWire = stripUndefined({
    ...question,
    isLate: true,
    latePauseStartedAtEpochMs: pauseAnchor,
    cardRewardDraw: 0,
    cardRewardKeep: 0,
    updatedAtEpochMs: nowMs,
  });

  const nextRound: RoundDocWire = stripUndefined({
    ...round,
    latePauseQuestionId: question.questionId,
    timers: {
      ...round.timers,
      pausedAtEpochMs: pauseAnchor,
    },
    updatedAtEpochMs: nowMs,
  });

  return { changed: true, round: nextRound, question: nextQuestion };
}

/**
 * Records a Hider's manual (or Vault photo) answer, enforces 0-card late/cannot-answer
 * penalty, and automatically resumes any question-timeout clock pause.
 */
export function applyAnswerQuestion(
  round: RoundDocWire,
  question: QuestionDocWire,
  params: {
    answerValue: string;
    answerNote?: string;
    photoUrl?: string;
    fromVaultId?: string;
    cannotAnswer?: boolean;
    answeredByMode?: string;
    targetGeometry?: Record<string, unknown>;
    nowMs: number;
  },
): { round: RoundDocWire; question: QuestionDocWire } {
  if (question.status !== 'pending') {
    throw new Error('This question is no longer pending.');
  }

  const cannotAnswer = params.cannotAnswer === true;
  const cleanPhotoUrl = params.photoUrl?.trim();
  if (question.category === 'photos' && !cannotAnswer && !cleanPhotoUrl) {
    throw new Error(
      'Photo questions require an uploaded or Vault photo (or "I cannot answer").',
    );
  }

  const cleanAnswer = cannotAnswer
    ? 'I cannot answer the question'
    : params.answerValue.trim() || (cleanPhotoUrl ? 'Photo Sent' : '');
  if (!cleanAnswer) {
    throw new Error('An answer value is required.');
  }

  const isLate = question.isLate || params.nowMs > question.dueAtEpochMs;
  const zeroCards = isLate || cannotAnswer;

  const nextQuestion: QuestionDocWire = stripUndefined({
    ...question,
    status: cannotAnswer ? 'cannot_answer' : 'answered',
    answeredAtEpochMs: params.nowMs,
    answerValue: cleanAnswer,
    ...(params.answeredByMode?.trim()
      ? { answeredByMode: params.answeredByMode.trim() }
      : {}),
    ...(params.targetGeometry
      ? { targetGeometry: params.targetGeometry }
      : {}),
    ...(params.answerNote?.trim()
      ? { answerNote: params.answerNote.trim() }
      : {}),
    ...(cleanPhotoUrl ? { photoUrl: cleanPhotoUrl } : {}),
    ...(params.fromVaultId?.trim()
      ? { fromVaultId: params.fromVaultId.trim() }
      : {}),
    isLate,
    cardRewardDraw: zeroCards
      ? 0
      : question.rewardDraw * question.askCountForDef,
    cardRewardKeep: zeroCards
      ? 0
      : question.rewardKeep * question.askCountForDef,
    updatedAtEpochMs: params.nowMs,
  });

  let nextRound: RoundDocWire = { ...round };
  if (
    nextRound.latePauseQuestionId === question.questionId &&
    nextRound.timers.pausedAtEpochMs != null
  ) {
    nextRound = applyResumeRound(nextRound, { nowMs: params.nowMs });
    delete nextRound.latePauseQuestionId;
  } else if (isLate && nextRound.timers.pausedAtEpochMs == null) {
    const overdueSec = Math.max(
      0,
      Math.round((params.nowMs - question.dueAtEpochMs) / 1000),
    );
    nextRound = {
      ...nextRound,
      timers: {
        ...nextRound.timers,
        totalPausedSec: (nextRound.timers.totalPausedSec ?? 0) + overdueSec,
        seekingPausedSec:
          (nextRound.timers.seekingPausedSec ?? 0) + overdueSec,
      },
    };
  }

  delete nextRound.activeQuestionId;
  nextRound.updatedAtEpochMs = params.nowMs;

  return {
    round: stripUndefined(nextRound),
    question: nextQuestion,
  };
}
