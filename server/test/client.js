// Headless integration test: joins the quiz room, spawns a bot, plays a full
// match and prints every state transition. Validates the state machine, schema
// sync, scoring/damage, skills and game-over on the real server.
const { Client } = require("colyseus.js");

const URL = process.env.URL || "ws://localhost:2567";
const DEADLINE_MS = 120000;

function players(state) {
  const out = [];
  state.players.forEach((p, key) => out.push({ key, name: p.name, bot: p.isBot, hp: p.hp, score: p.score, charge: p.charge, answered: p.answered }));
  return out;
}

(async () => {
  const client = new Client(URL);
  const t0 = Date.now();
  let lastPhase = null;
  let answeredRound = -1;
  let usedSkillRound = -1;
  let done = false;

  const room = await client.joinOrCreate("quiz", { name: "تستر", deviceId: "test-client-1" });
  console.log(`JOINED room=${room.roomId} session=${room.sessionId}`);

  room.onMessage("skill:5050", (m) => console.log(`  ◆ skill:5050 removed=${JSON.stringify(m.removed)}`));
  room.onMessage("emote", (m) => console.log(`  ◆ emote ${JSON.stringify(m)}`));
  room.onMessage("gameOver", (m) => console.log(`  ◆ gameOver ${JSON.stringify(m)}`));

  // spawn a bot opponent immediately (unless testing human-vs-human pairing)
  if (!process.env.NO_READY) room.send("ready");

  const finish = (label) => {
    if (done) return;
    done = true;
    console.log(`\n==== ${label} ====`);
    console.log("final players:", JSON.stringify(players(room.state), null, 0));
    console.log("winnerId:", room.state.winnerId || "(draw)");
    room.leave();
    setTimeout(() => process.exit(0), 300);
  };

  room.onStateChange((state) => {
    const phase = state.phase;

    if (phase !== lastPhase) {
      console.log(`\n[${((Date.now() - t0) / 1000).toFixed(1)}s] PHASE ${lastPhase || "-"} -> ${phase}  (round ${state.round}/${state.totalRounds})`);
      if (phase === "SHOW_QUESTION") {
        const opts = [];
        state.options.forEach((o) => opts.push(o));
        console.log(`  Q: ${state.questionText}`);
        console.log(`  options: ${opts.join(" | ")}  category=${state.category}`);
      }
      if (phase === "RESOLUTION_PHASE") {
        console.log(`  correctIndex=${state.correctIndex}`);
        console.log(`  players: ${JSON.stringify(players(state))}`);
        if (process.env.QUICK) return finish("QUICK: round 1 resolved");
      }
      lastPhase = phase;
    }

    const me = state.players.get(room.sessionId);

    // answer once per round during the answer window
    if (phase === "ANSWER_PHASE" && me && !me.answered && answeredRound !== state.round) {
      answeredRound = state.round;
      const index = Math.floor(Math.random() * state.options.length);
      setTimeout(() => { if (!done) { room.send("answer", { index }); console.log(`  → answered index=${index}`); } }, 400 + Math.random() * 1500);
    }

    // cast a skill when fully charged
    if ((phase === "ANSWER_PHASE" || phase === "SHOW_QUESTION") && me && me.charge >= 100 && usedSkillRound !== state.round) {
      usedSkillRound = state.round;
      const skill = ["fiftyfifty", "double", "shield", "freeze"][Math.floor(Math.random() * 4)];
      room.send("useSkill", { skill });
      console.log(`  → useSkill ${skill} (charge ${me.charge})`);
    }

    if (phase === "GAME_OVER") finish("GAME OVER");
  });

  room.onLeave((code) => { console.log(`LEFT code=${code}`); if (!done) process.exit(0); });
  room.onError((code, msg) => { console.log(`ERROR ${code} ${msg}`); process.exit(1); });

  setTimeout(() => finish("DEADLINE REACHED"), DEADLINE_MS);
})().catch((e) => { console.error("FATAL", e); process.exit(1); });
