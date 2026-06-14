import { Room, Client, Delayed } from "@colyseus/core";
import { ArraySchema } from "@colyseus/schema";
import { QuizState } from "./schema/QuizState";
import { Player } from "./schema/Player";
import { Question, pickRounds } from "../data/questions";
import { Phase, Skill, ALL_SKILLS, CONFIG, SkillType } from "../protocol";

interface JoinOptions {
  name?: string;
  deviceId?: string;
  avatarId?: string;
}

/**
 * Simultaneous turn-based strategy quiz room.
 *
 * State machine (server-authoritative, driven by this.clock):
 *   WAITING_FOR_PLAYERS -> SHOW_QUESTION -> ANSWER_PHASE -> RESOLUTION_PHASE -> (loop) -> GAME_OVER
 */
export class QuizRoom extends Room<QuizState> {
  maxClients = CONFIG.maxClients;

  private questions: Question[] = [];
  private answers = new Map<string, { index: number; time: number }>();
  private rematchVotes = new Set<string>();

  private phaseTimer?: Delayed;
  private botTimer?: Delayed;
  private botAnswerTimer?: Delayed;
  private started = false;

  // -----------------------------------------------------------------------
  // lifecycle
  // -----------------------------------------------------------------------
  onCreate() {
    this.setState(new QuizState());
    this.state.totalRounds = CONFIG.totalRounds;
    this.state.message = "در انتظار حریف...";

    this.onMessage("ready", (client) => this.onReady(client));
    this.onMessage("answer", (client, msg) => this.onAnswer(client, msg));
    this.onMessage("useSkill", (client, msg) => this.onUseSkill(client, msg));
    this.onMessage("emote", (client, msg) => this.onEmote(client, msg));
    this.onMessage("rematch", (client) => this.onRematch(client));

    console.log(`[QuizRoom ${this.roomId}] created`);
  }

  onJoin(client: Client, options: JoinOptions = {}) {
    const p = new Player();
    p.sessionId = client.sessionId;
    p.name = (options.name && options.name.trim()) || "بازیکن";
    p.avatarId = options.avatarId || "";
    p.hp = CONFIG.startHp;
    this.state.players.set(client.sessionId, p);
    console.log(`[QuizRoom ${this.roomId}] ${p.name} joined (${client.sessionId})`);

    if (this.humanCount() >= 2) {
      // two humans -> start
      this.clearTimer("botTimer");
      this.beginCountdown();
    } else {
      // wait for an opponent; spawn a bot if nobody shows up
      this.state.message = "در انتظار حریف...";
      this.clearTimer("botTimer");
      this.botTimer = this.clock.setTimeout(() => this.addBot(), CONFIG.botWaitMs);
    }
  }

  async onLeave(client: Client, consented: boolean) {
    const p = this.state.players.get(client.sessionId);
    if (p) p.connected = false;
    console.log(`[QuizRoom ${this.roomId}] ${client.sessionId} left (consented=${consented})`);

    if (!this.started) {
      // pre-match: just drop them
      this.state.players.delete(client.sessionId);
      return;
    }

    // mid-match: if no connected humans remain, end & dispose
    if (this.connectedHumanCount() === 0) {
      this.clearAllTimers();
      this.disconnect();
    }
  }

  onDispose() {
    this.clearAllTimers();
    console.log(`[QuizRoom ${this.roomId}] disposed`);
  }

  // -----------------------------------------------------------------------
  // matchmaking / start
  // -----------------------------------------------------------------------
  private onReady(client: Client) {
    const p = this.state.players.get(client.sessionId);
    if (!p) return;
    p.ready = true;
    // "ready" while alone == "play against a bot now"
    if (this.state.phase === Phase.WAITING_FOR_PLAYERS && this.humanCount() < 2) {
      this.clearTimer("botTimer");
      this.addBot();
    }
  }

  private addBot() {
    if (this.started || this.state.players.size >= CONFIG.maxClients) return;
    const bot = new Player();
    bot.sessionId = "bot-" + Math.random().toString(36).slice(2, 8);
    bot.name = this.randomBotName();
    bot.isBot = true;
    bot.connected = true;
    bot.ready = true;
    bot.hp = CONFIG.startHp;
    this.state.players.set(bot.sessionId, bot);
    console.log(`[QuizRoom ${this.roomId}] bot ${bot.name} added`);
    this.beginCountdown();
  }

  private beginCountdown() {
    if (this.started) return;
    this.started = true;
    this.lock(); // no more joins for this match
    this.questions = pickRounds(CONFIG.totalRounds);
    this.state.totalRounds = this.questions.length;
    this.state.message = "آماده‌باش...";
    this.setPhase(Phase.WAITING_FOR_PLAYERS, CONFIG.startCountdownMs, () => this.beginRound(1));
  }

  // -----------------------------------------------------------------------
  // round flow
  // -----------------------------------------------------------------------
  private beginRound(round: number) {
    if (round > this.questions.length) {
      this.endGame();
      return;
    }
    const q = this.questions[round - 1];
    this.answers.clear();

    this.state.players.forEach((p) => {
      p.answered = false;
      p.answerIndex = -1;
      p.lastCorrect = false;
      p.roundPoints = 0;
      p.frozen = false;
      p.activeSkill = "";
    });

    this.state.round = round;
    this.state.questionId = q.id;
    this.state.questionText = q.q;
    this.state.category = q.category;
    this.state.options = new ArraySchema<string>(...q.options);
    this.state.correctIndex = -1;
    this.state.message = `سؤال ${round} از ${this.questions.length}`;

    this.setPhase(Phase.SHOW_QUESTION, CONFIG.showQuestionMs, () => this.startAnswerPhase());
  }

  private startAnswerPhase() {
    this.state.message = "پاسخ بده!";
    this.setPhase(Phase.ANSWER_PHASE, CONFIG.answerMs, () => this.resolveRound());
    this.scheduleBotPlay();
  }

  private resolveRound() {
    this.clearTimer("phaseTimer");
    this.clearTimer("botAnswerTimer");

    const q = this.questions[this.state.round - 1];
    this.state.correctIndex = q.answer;

    const answerWindowEnd = this.state.phaseEndsAt; // ANSWER_PHASE deadline (server ms)

    // first pass: resolve correctness + points for each player
    this.state.players.forEach((p) => {
      const a = this.answers.get(p.sessionId);
      const chosen = a ? a.index : -1;
      p.answerIndex = chosen;
      const correct = chosen === q.answer;
      p.lastCorrect = correct;

      if (correct) {
        const remainingMs = Math.max(0, answerWindowEnd - (a ? a.time : answerWindowEnd));
        let timeBonus = Math.round(CONFIG.maxTimeBonus * clamp01(remainingMs / CONFIG.answerMs));
        if (p.frozen) timeBonus = Math.floor(timeBonus / 2);
        let pts = CONFIG.basePoints + timeBonus;
        if (p.doubleNext) {
          pts *= 2;
          p.doubleNext = false;
        }
        p.score += pts;
        p.roundPoints = pts;
        p.streak += 1;
        p.charge = Math.min(100, p.charge + CONFIG.chargePerCorrect);
      } else {
        p.streak = 0;
        p.roundPoints = 0;
      }
    });

    // second pass: apply damage from each correct answerer to the opponent
    this.state.players.forEach((attacker) => {
      if (!attacker.lastCorrect) return;
      const streakBonus = Math.min(CONFIG.maxStreakBonus, CONFIG.streakDamageBonus * Math.max(0, attacker.streak - 1));
      let dmg = CONFIG.damageOnHit + streakBonus;
      this.state.players.forEach((target) => {
        if (target.sessionId === attacker.sessionId) return;
        if (target.shield) {
          target.shield = false; // absorbed
          target.activeSkill = "shield_break";
          dmg = 0;
        }
        target.hp = Math.max(0, target.hp - dmg);
      });
    });

    this.state.phase = Phase.RESOLUTION_PHASE;
    this.state.phaseDuration = CONFIG.resolutionMs;
    this.state.phaseEndsAt = Date.now() + CONFIG.resolutionMs;
    this.state.message = "نتیجه دور";

    this.phaseTimer = this.clock.setTimeout(() => {
      if (this.anyDead()) {
        this.endGame();
      } else {
        this.beginRound(this.state.round + 1);
      }
    }, CONFIG.resolutionMs);
  }

  private endGame() {
    this.clearAllTimers();
    this.state.phase = Phase.GAME_OVER;
    this.state.correctIndex = this.questions[this.state.round - 1]?.answer ?? -1;

    const players = Array.from(this.state.players.values());
    let winner = "";
    const alive = players.filter((p) => p.hp > 0);
    if (alive.length === 1) {
      winner = alive[0].sessionId;
    } else {
      // compare score, then hp
      const sorted = players.slice().sort((a, b) => b.score - a.score || b.hp - a.hp);
      if (sorted.length >= 2 && (sorted[0].score !== sorted[1].score || sorted[0].hp !== sorted[1].hp)) {
        winner = sorted[0].sessionId;
      } else if (sorted.length === 1) {
        winner = sorted[0].sessionId;
      }
    }
    this.state.winnerId = winner;
    this.state.message = winner ? "پایان بازی" : "مساوی!";
    this.state.phaseDuration = CONFIG.gameOverHoldMs;
    this.state.phaseEndsAt = Date.now() + CONFIG.gameOverHoldMs;

    this.broadcast("gameOver", { winnerId: winner });
    this.phaseTimer = this.clock.setTimeout(() => this.disconnect(), CONFIG.gameOverHoldMs);
  }

  // -----------------------------------------------------------------------
  // player messages
  // -----------------------------------------------------------------------
  private onAnswer(client: Client, msg: { index?: number } = {}) {
    if (this.state.phase !== Phase.ANSWER_PHASE) return;
    const p = this.state.players.get(client.sessionId);
    if (!p || p.answered) return;
    const index = Number(msg.index);
    if (!Number.isInteger(index) || index < 0 || index >= this.state.options.length) return;

    this.recordAnswer(p, index);
    this.maybeResolveEarly();
  }

  private recordAnswer(p: Player, index: number) {
    this.answers.set(p.sessionId, { index, time: Date.now() });
    p.answered = true; // visible to the opponent ("حریف پاسخ داد") — the chosen index stays hidden until resolution
  }

  private onUseSkill(client: Client, msg: { skill?: string } = {}) {
    const p = this.state.players.get(client.sessionId);
    if (!p) return;
    this.castSkill(p, msg.skill as SkillType, client);
  }

  private castSkill(p: Player, skill: SkillType, client?: Client) {
    const usablePhase = this.state.phase === Phase.SHOW_QUESTION || this.state.phase === Phase.ANSWER_PHASE;
    if (!usablePhase) return;
    if (!ALL_SKILLS.includes(skill)) return;
    if (p.charge < CONFIG.skillCost) return;

    p.charge -= CONFIG.skillCost;

    switch (skill) {
      case Skill.FIFTYFIFTY: {
        const q = this.questions[this.state.round - 1];
        const wrong: number[] = [];
        for (let i = 0; i < this.state.options.length; i++) if (i !== q.answer) wrong.push(i);
        shuffleInPlace(wrong);
        const removed = wrong.slice(0, 2);
        p.activeSkill = "fiftyfifty";
        if (client) client.send("skill:5050", { removed });
        break;
      }
      case Skill.FREEZE: {
        this.state.players.forEach((other) => {
          if (other.sessionId !== p.sessionId) {
            other.frozen = true;
            other.activeSkill = "frozen";
          }
        });
        p.activeSkill = "freeze_cast";
        break;
      }
      case Skill.SHIELD: {
        p.shield = true;
        p.activeSkill = "shield";
        break;
      }
      case Skill.DOUBLE: {
        p.doubleNext = true;
        p.activeSkill = "double";
        break;
      }
    }
  }

  private onEmote(client: Client, msg: { id?: number } = {}) {
    this.broadcast("emote", { from: client.sessionId, id: Number(msg.id) || 0 }, { except: client });
  }

  private onRematch(client: Client) {
    if (this.state.phase !== Phase.GAME_OVER) return;
    this.rematchVotes.add(client.sessionId);
    const humans = this.connectedHumanCount();
    if (this.rematchVotes.size >= humans) {
      this.restartMatch();
    }
  }

  private restartMatch() {
    this.clearAllTimers();
    this.rematchVotes.clear();
    this.answers.clear();
    this.questions = pickRounds(CONFIG.totalRounds);
    this.state.totalRounds = this.questions.length;
    this.state.winnerId = "";
    this.state.round = 0;
    this.state.players.forEach((p) => {
      p.score = 0;
      p.hp = CONFIG.startHp;
      p.streak = 0;
      p.charge = 0;
      p.shield = false;
      p.doubleNext = false;
      p.frozen = false;
      p.answered = false;
      p.answerIndex = -1;
      p.activeSkill = "";
    });
    this.state.message = "بازی مجدد...";
    this.setPhase(Phase.WAITING_FOR_PLAYERS, CONFIG.startCountdownMs, () => this.beginRound(1));
  }

  // -----------------------------------------------------------------------
  // bot AI
  // -----------------------------------------------------------------------
  private scheduleBotPlay() {
    const bot = this.getBot();
    if (!bot) return;

    // maybe cast a skill early
    if (bot.charge >= CONFIG.skillCost && Math.random() < CONFIG.botSkillChance) {
      const skill = ALL_SKILLS[Math.floor(Math.random() * ALL_SKILLS.length)];
      this.clock.setTimeout(() => this.castSkill(bot, skill), 300 + Math.random() * 800);
    }

    const q = this.questions[this.state.round - 1];
    const think = clamp(
      CONFIG.botMinThinkMs + Math.random() * (CONFIG.botMaxThinkMs - CONFIG.botMinThinkMs),
      CONFIG.botMinThinkMs,
      CONFIG.answerMs - 500
    );
    this.botAnswerTimer = this.clock.setTimeout(() => {
      if (this.state.phase !== Phase.ANSWER_PHASE || bot.answered) return;
      let acc = CONFIG.botAccuracy;
      if (bot.frozen) acc -= 0.15;
      let index: number;
      if (Math.random() < acc) {
        index = q.answer;
      } else {
        const wrong: number[] = [];
        for (let i = 0; i < this.state.options.length; i++) if (i !== q.answer) wrong.push(i);
        index = wrong[Math.floor(Math.random() * wrong.length)];
      }
      this.recordAnswer(bot, index);
      this.maybeResolveEarly();
    }, think);
  }

  // -----------------------------------------------------------------------
  // helpers
  // -----------------------------------------------------------------------
  private maybeResolveEarly() {
    const everyoneAnswered = Array.from(this.state.players.values())
      .filter((p) => p.connected)
      .every((p) => p.answered);
    if (everyoneAnswered) {
      this.clearTimer("phaseTimer");
      this.clearTimer("botAnswerTimer");
      // brief grace so the last answerer sees their tap register
      this.phaseTimer = this.clock.setTimeout(() => this.resolveRound(), 600);
    }
  }

  private setPhase(phase: string, durationMs: number, onEnd?: () => void) {
    this.clearTimer("phaseTimer");
    this.state.phase = phase;
    this.state.phaseDuration = durationMs;
    this.state.phaseEndsAt = Date.now() + durationMs;
    if (durationMs > 0 && onEnd) this.phaseTimer = this.clock.setTimeout(onEnd, durationMs);
  }

  private getBot(): Player | undefined {
    let bot: Player | undefined;
    this.state.players.forEach((p) => {
      if (p.isBot) bot = p;
    });
    return bot;
  }

  private humanCount(): number {
    let n = 0;
    this.state.players.forEach((p) => {
      if (!p.isBot) n++;
    });
    return n;
  }

  private connectedHumanCount(): number {
    let n = 0;
    this.state.players.forEach((p) => {
      if (!p.isBot && p.connected) n++;
    });
    return n;
  }

  private anyDead(): boolean {
    let dead = false;
    this.state.players.forEach((p) => {
      if (p.hp <= 0) dead = true;
    });
    return dead;
  }

  private clearTimer(name: "phaseTimer" | "botTimer" | "botAnswerTimer") {
    const t = this[name];
    if (t) {
      t.clear();
      this[name] = undefined;
    }
  }

  private clearAllTimers() {
    this.clearTimer("phaseTimer");
    this.clearTimer("botTimer");
    this.clearTimer("botAnswerTimer");
  }

  private randomBotName(): string {
    const names = ["کاپیتان", "ربات‌خان", "هوش‌مصنوعی", "استاد", "رقیب", "نابغه", "کوییز‌بات"];
    return names[Math.floor(Math.random() * names.length)];
  }
}

// ---- small numeric utils --------------------------------------------------
function clamp(v: number, lo: number, hi: number) {
  return Math.max(lo, Math.min(hi, v));
}
function clamp01(v: number) {
  return Math.max(0, Math.min(1, v));
}
function shuffleInPlace<T>(a: T[]) {
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
}
