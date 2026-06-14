# Quiz Online — Colyseus Server

Realtime server for the **Simultaneous Turn-Based Strategy Quiz** game. The server
is the single source of truth: matchmaking, the turn state machine, timers, score
and damage calculation, and skills all run here. The Defold client only renders.

## Run

```bash
cd server
npm install
npm start          # ts-node src/index.ts  ->  ws://localhost:2567
# or: npm run dev  (auto-restart on change)
```

- WebSocket endpoint: `ws://localhost:2567`
- Room name: `quiz`
- Live monitor: http://localhost:2567/colyseus
- Health check: http://localhost:2567/health

## State machine

```
WAITING_FOR_PLAYERS ─▶ SHOW_QUESTION ─▶ ANSWER_PHASE ─▶ RESOLUTION_PHASE ─┐
        ▲                                                                  │
        └──────────────────── (next round, until totalRounds) ◀───────────┘
                                       │
                                       ▼
                                   GAME_OVER
```

Phases are advanced with `this.clock.setTimeout`. If a player is alone for
`botWaitMs` (or sends `ready`), a **bot opponent** is spawned so the runtime
connection can be tested solo.

## Protocol

Join options: `{ name, deviceId, avatarId }` on room `"quiz"`.

Client → Server messages:

| type        | payload            | when                         |
|-------------|--------------------|------------------------------|
| `ready`     | —                  | WAITING (also: play vs bot)  |
| `answer`    | `{ index }`        | ANSWER_PHASE                 |
| `useSkill`  | `{ skill }`        | SHOW_QUESTION / ANSWER_PHASE |
| `emote`     | `{ id }`           | any                          |
| `rematch`   | —                  | GAME_OVER                    |

Skills: `fiftyfifty`, `freeze`, `shield`, `double` (each costs `skillCost` charge).

Server → Client messages: `skill:5050 { removed:[i,j] }` (private), `emote { from, id }`,
`gameOver { winnerId }`. Everything else is synchronized via the `QuizState` schema.

Tunables live in `src/protocol.ts` (`CONFIG`).
