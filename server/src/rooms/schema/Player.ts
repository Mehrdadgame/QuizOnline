import { Schema, type } from "@colyseus/schema";

/**
 * Per-player synchronized state. Mutating any @type field automatically
 * pushes a patch to every connected client (Defold reads them via callbacks).
 */
export class Player extends Schema {
  @type("string") sessionId = "";
  @type("string") name = "Player";
  @type("string") avatarId = "";
  @type("boolean") connected = true;
  @type("boolean") isBot = false;

  @type("boolean") ready = false;

  // combat / scoring
  @type("number") score = 0;
  @type("number") hp = 100;
  @type("number") streak = 0;

  // this-round answer state
  @type("boolean") answered = false;
  @type("int8") answerIndex = -1; // revealed (kept -1 until RESOLUTION on the wire? see room)
  @type("boolean") lastCorrect = false;
  @type("number") roundPoints = 0; // points gained in the last resolved round (for floaters)

  // skills
  @type("number") charge = 0; // 0..100, builds with correct answers
  @type("string") activeSkill = ""; // current visible skill effect on THIS player (for VFX)
  @type("boolean") shield = false;
  @type("boolean") doubleNext = false;
  @type("boolean") frozen = false; // opponent froze me this round

  // ---- server-only helpers (not synchronized) --------------------------
  // these live on the instance but are not @type, so they stay server-side
  answerTimeMs = -1; // when (server clock) the answer was submitted
}
