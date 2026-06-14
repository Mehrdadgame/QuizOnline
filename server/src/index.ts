import { Server } from "@colyseus/core";
import { WebSocketTransport } from "@colyseus/ws-transport";
import { monitor } from "@colyseus/monitor";
import express from "express";
import { createServer } from "http";
import { QuizRoom } from "./rooms/QuizRoom";

const port = Number(process.env.PORT) || 2567;

const app = express();
app.use(express.json());

// simple health/test endpoints (the Defold client can ping these)
app.get("/health", (_req, res) => res.json({ ok: true, ts: Date.now() }));
app.get("/test", (_req, res) => res.json({ ok: true, msg: "quiz-online server" }));

// live room inspector at http://localhost:2567/colyseus
app.use("/colyseus", monitor());

const httpServer = createServer(app);
const gameServer = new Server({
  transport: new WebSocketTransport({ server: httpServer }),
});

gameServer.define("quiz", QuizRoom);

gameServer.listen(port).then(() => {
  console.log("============================================");
  console.log(` Quiz Online — Colyseus server`);
  console.log(` listening on   ws://localhost:${port}`);
  console.log(` room           "quiz"`);
  console.log(` monitor        http://localhost:${port}/colyseus`);
  console.log("============================================");
});
