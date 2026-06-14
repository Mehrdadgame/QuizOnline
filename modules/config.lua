-- Central configuration. Edit the placeholder Rastar keys to match your
-- game in the Rastar admin panel. The realtime (Colyseus) URL points at the
-- local dev server by default.
local M = {}

M.is_html5 = (html5 ~= nil)

-- ─── Rastar backend (registration, profile, leaderboard, currency, ...) ───
M.rastar = {
	-- baziche dev backend. CORS is open for localhost:8123 + mehrdadgame.github.io.
	base_url          = "https://baziche-api-dev.rastar.ir",
	app_id            = "", -- single-app backend: x-app-id not required
	fallback_base_url = "http://localhost:8123/rastarapi", -- desktop-behind-proxy retry
	timeout           = 15,
	log               = true,

	-- ⚠️ APP-SPECIFIC — replace with the real ids/keys from the Rastar panel.
	-- Calls that use a missing/placeholder key degrade gracefully (logged, skipped).
	game_id         = "REPLACE_WITH_GAME_UUID", -- /games/{id}/send-score, send-result
	leaderboard_key = "weekly_Leaderboard",     -- /leaderboards/key/{key}
	currency_key    = "coin",                   -- /currencies/{key}
	energy_key      = "energy",                 -- /energies/key/{key}
	daily_streak_key = "daily_login",           -- /streaks/{key}
}

-- ─── Colyseus realtime server ───────────────────────────────────────────
M.colyseus = {
	url  = "ws://localhost:2567", -- deploy: wss://your-host
	room = "quiz",
}

-- ─── Local (client-side, display-only) gameplay hints ───────────────────
-- The server is authoritative; these only help the UI label things before
-- the first state patch arrives.
M.game = {
	option_count = 4,
}

return M
