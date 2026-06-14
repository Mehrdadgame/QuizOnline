-- Colyseus client wrapper. Connects to the realtime quiz room, mirrors the
-- synchronized schema into a plain Lua snapshot (M.state) and emits decoupled
-- events the screens listen to. The server stays authoritative — this layer
-- only reflects state and forwards player intents.
--
-- Emitted events:
--   net:connecting          ()                        join started
--   net:connected           (room)                    join succeeded
--   net:error               (err)                     join / runtime error
--   net:leave               (code)                    room closed / left
--   net:state               (snapshot)                any state patch
--   net:phase               (phase, prev_phase)       phase transition
--   net:round               (round, prev_round)       new round
--   net:skill5050           ({removed = {i, j}})       private 50:50 result
--   net:emote               ({from, id})              opponent emote
--   net:gameover            ({winnerId})              match finished
local Colyseus = require "colyseus.sdk"
local config   = require "modules.config"
local events   = require "modules.events"

local M = {
	client = nil,
	room = nil,
	connected = false,
	me = nil,        -- my session id
	state = nil,     -- normalized snapshot
	last_5050 = nil, -- {removed = {...}} for the current round
}

local _last_phase = nil
local _last_round = nil

-- ───────────────────────────── snapshot ─────────────────────────────────
local function snapshot(state)
	local snap = {
		phase = state.phase,
		round = state.round,
		totalRounds = state.totalRounds,
		phaseEndsAt = state.phaseEndsAt,
		phaseDuration = state.phaseDuration,
		questionId = state.questionId,
		questionText = state.questionText,
		category = state.category,
		correctIndex = state.correctIndex,
		winnerId = state.winnerId,
		message = state.message,
		options = {},
		players = {},
		me = M.me,
	}

	if state.options and state.options.each then
		state.options:each(function(v, i) snap.options[i] = v end)
	end

	if state.players and state.players.each then
		state.players:each(function(p, sid)
			snap.players[sid] = {
				sessionId = p.sessionId, name = p.name, avatarId = p.avatarId,
				connected = p.connected, isBot = p.isBot, ready = p.ready,
				score = p.score, hp = p.hp, streak = p.streak,
				answered = p.answered, answerIndex = p.answerIndex,
				lastCorrect = p.lastCorrect, roundPoints = p.roundPoints,
				charge = p.charge, activeSkill = p.activeSkill,
				shield = p.shield, doubleNext = p.doubleNext, frozen = p.frozen,
			}
		end)
	end

	-- convenience refs
	snap.mine = snap.players[M.me]
	for sid, p in pairs(snap.players) do
		if sid ~= M.me then snap.opp = p end
	end
	return snap
end

local function on_state_change(state)
	local snap = snapshot(state)
	M.state = snap

	if snap.round ~= _last_round then
		local prev = _last_round
		_last_round = snap.round
		M.last_5050 = nil -- 50:50 result is per-round
		events.emit("net:round", snap.round, prev)
	end

	events.emit("net:state", snap)

	if snap.phase ~= _last_phase then
		local prev = _last_phase
		_last_phase = snap.phase
		events.emit("net:phase", snap.phase, prev)
	end
end

-- ───────────────────────────── connection ───────────────────────────────
-- opts: { name, deviceId, avatarId }
function M.connect(opts, cb)
	cb = cb or function() end
	opts = opts or {}
	M.disconnect()
	_last_phase, _last_round = nil, nil

	events.emit("net:connecting")
	M.client = Colyseus.Client(config.colyseus.url)
	M.client:join_or_create(config.colyseus.room, opts, function(err, room)
		if err then
			print("[net] join error: " .. tostring(err and err.message or err))
			events.emit("net:error", err)
			return cb(false, err)
		end

		M.room = room
		M.me = room.session_id
		M.connected = true
		print("[net] joined room " .. tostring(room.room_id) .. " as " .. tostring(M.me))

		room:on("statechange", on_state_change)

		room:on_message("skill:5050", function(message)
			M.last_5050 = { removed = (message and message.removed) or {} }
			events.emit("net:skill5050", M.last_5050)
		end)
		room:on_message("emote", function(message)
			events.emit("net:emote", message)
		end)
		room:on_message("gameOver", function(message)
			events.emit("net:gameover", message)
		end)

		room:on("error", function(code, msg)
			print("[net] room error: " .. tostring(code) .. " " .. tostring(msg))
			events.emit("net:error", { code = code, message = msg })
		end)
		room:on("leave", function(code)
			print("[net] left room, code: " .. tostring(code))
			M.connected = false
			events.emit("net:leave", code)
		end)

		events.emit("net:connected", room)
		cb(true, room)
	end)
end

-- ───────────────────────────── player intents ───────────────────────────
function M.send_ready()        if M.room then M.room:send("ready") end end
function M.send_answer(index)  if M.room then M.room:send("answer", { index = index }) end end
function M.use_skill(skill)    if M.room then M.room:send("useSkill", { skill = skill }) end end
function M.send_emote(id)      if M.room then M.room:send("emote", { id = id } ) end end
function M.send_rematch()      if M.room then M.room:send("rematch") end end

function M.disconnect()
	if M.room then
		pcall(function() M.room:leave() end)
	end
	M.room = nil
	M.connected = false
	M.state = nil
	M.me = nil
end

return M
