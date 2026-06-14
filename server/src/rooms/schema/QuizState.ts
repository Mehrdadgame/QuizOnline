import { Schema, type, MapSchema, ArraySchema } from "@colyseus/schema";
import { Player } from "./Player";

/**
 * Root synchronized room state. The Defold client mirrors this whole object
 * via schema callbacks; the server is the single source of truth.
 */
export class QuizState extends Schema {
  @type("string") phase = "WAITING_FOR_PLAYERS";
  @type("number") round = 0;
  @type("number") totalRounds = 7;

  // phaseEndsAt is the server epoch-ms deadline of the current phase;
  // phaseDuration lets the client run a skew-free local countdown.
  @type("number") phaseEndsAt = 0;
  @type("number") phaseDuration = 0;

  // current question
  @type("string") questionId = "";
  @type("string") questionText = "";
  @type("string") category = "";
  @type(["string"]) options = new ArraySchema<string>();
  @type("int8") correctIndex = -1; // -1 until RESOLUTION/GAME_OVER

  @type({ map: Player }) players = new MapSchema<Player>();

  @type("string") winnerId = ""; // set at GAME_OVER ("" = draw)
  @type("string") message = "در انتظار حریف...";
}
