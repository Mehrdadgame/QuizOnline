/**
 * Shared protocol constants between the Colyseus server and the Defold client.
 * Keep this in sync with `modules/protocol.lua` on the Defold side.
 */

// ---- Game phases (state machine) ----------------------------------------
export const Phase = {
  WAITING_FOR_PLAYERS: "WAITING_FOR_PLAYERS",
  SHOW_QUESTION: "SHOW_QUESTION",
  ANSWER_PHASE: "ANSWER_PHASE",
  RESOLUTION_PHASE: "RESOLUTION_PHASE",
  GAME_OVER: "GAME_OVER",
} as const;
export type PhaseType = (typeof Phase)[keyof typeof Phase];

// ---- Skills -------------------------------------------------------------
export const Skill = {
  FIFTYFIFTY: "fiftyfifty", // remove two wrong options for this round
  FREEZE: "freeze", // halve opponent's time-bonus this round
  SHIELD: "shield", // block the next incoming damage
  DOUBLE: "double", // double the points of your next correct answer
} as const;
export type SkillType = (typeof Skill)[keyof typeof Skill];
export const ALL_SKILLS: SkillType[] = [
  Skill.FIFTYFIFTY,
  Skill.FREEZE,
  Skill.SHIELD,
  Skill.DOUBLE,
];

// ---- Tunable game configuration -----------------------------------------
export const CONFIG = {
  maxClients: 2,
  totalRounds: 7,

  // phase durations (ms)
  showQuestionMs: 2200,
  answerMs: 11000,
  resolutionMs: 3600,
  gameOverHoldMs: 60000, // keep the room alive a bit for rematch / reading

  // matchmaking
  botWaitMs: 7000, // if still alone after this, spawn a bot opponent
  startCountdownMs: 1500, // short countdown once both players are present

  // economy / combat
  startHp: 100,
  basePoints: 100,
  maxTimeBonus: 100,
  damageOnHit: 16,
  streakDamageBonus: 4, // extra damage per streak step (capped)
  maxStreakBonus: 16,
  chargePerCorrect: 25, // skill charge gained per correct answer
  skillCost: 100, // charge required to cast a skill

  // bot behaviour
  botAccuracy: 0.6, // probability the bot answers correctly
  botMinThinkMs: 1500,
  botMaxThinkMs: 7500,
  botSkillChance: 0.35, // chance the bot casts a skill when charged
} as const;
