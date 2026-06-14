-- High-level wrapper around the Rastar SDK that the UI talks to. It surfaces
-- every major backend subsystem (auth/profile, currency, energy, leaderboard,
-- score/events, avatars, shops, tasks, streaks/daily, chance games, friends,
-- clans, gifts, prizes, user-data, global variables, exchange) and caches the
-- bits the HUD needs. Missing/placeholder keys degrade gracefully: the call is
-- logged and the callback fires with ok=false instead of crashing the game.
--
-- Two access levels are re-exported:
--   M.raw  = require "rastar.rastar"  (hand-written core: auth/score/leaderboard/currency)
--   M.api  = require "rastar.api"     (223 generated wrappers for every endpoint)
local rastar = require "rastar.rastar"
local api    = require "rastar.api"
local config = require "modules.config"
local device = require "modules.device"
local events = require "modules.events"

local R = config.rastar

local M = {
	inited      = false,
	profile     = nil,
	account     = { name = nil, device_id = nil },
	currency    = { id = nil, key = R.currency_key, value = 0, name = nil },
	energy      = { value = nil, max = nil },
	leaderboard = { id = nil, key = R.leaderboard_key, calc = nil, name = nil },
	raw = rastar,
	api = api,
}

local function noop() end

-- M.profile must only ever be a table (or nil). On failure the SDK passes an
-- error STRING as the data arg, so never store it as the profile.
local function set_profile(ok, p)
	if ok and type(p) == "table" then M.profile = p end
end

-- ───────────────────────────── init / login ─────────────────────────────
local function resolve_base()
	local base = R.base_url
	if config.is_html5 then
		local ok, override = pcall(html5.run, "(window.RASTAR_API || '')")
		if ok and type(override) == "string" and override ~= "" then base = override end
	end
	return base
end

function M.init()
	if M.inited then return end
	rastar.init({
		base_url          = resolve_base(),
		app_id            = R.app_id,
		game_id           = R.game_id,
		fallback_base_url = R.fallback_base_url,
		timeout           = R.timeout,
		log               = R.log,
	})
	M.inited = true
end

function M.is_logged_in()
	return rastar.is_logged_in()
end

-- Frictionless device login (creates the account on first run). If `name` is
-- given it is saved to the server profile; otherwise the existing name is read.
function M.login(name, cb)
	cb = cb or noop
	M.init()
	local local_profile = device.load()
	local device_id = device.ensure_device_id(local_profile)
	M.account.device_id = device_id
	if name and name ~= "" then
		local_profile.name = name
		device.save(local_profile)
	end

	rastar.device_login(device_id, function(ok, auth)
		if not ok then
			print("[rastar] login failed: " .. tostring(auth))
			events.emit("rastar:login", false, auth)
			return cb(false, auth)
		end

		local function finish()
			if type(M.profile) == "table" then
				M.account.name = M.profile.name or M.profile.firstName or name
			else
				M.account.name = name
			end
			M.bootstrap()
			events.emit("rastar:login", true, M.profile)
			cb(true, M.profile)
		end

		if name and name ~= "" then
			rastar.update_profile({ name = name }, function(ok2, data)
				set_profile(ok2, data)
				if type(M.profile) ~= "table" then
					rastar.get_profile(function(ok3, p) set_profile(ok3, p); finish() end)
				else
					finish()
				end
			end)
		else
			rastar.get_profile(function(ok2, p)
				set_profile(ok2, p)
				finish()
			end)
		end
	end)
end

-- Fetch the economy/leaderboard ids the HUD needs (fire-and-forget; emits events).
function M.bootstrap()
	M.refresh_currency()
	M.refresh_energy()
	M.ensure_leaderboard()
	M.refresh_global_vars()
end

function M.update_name(name, cb)
	cb = cb or noop
	rastar.update_profile({ name = name }, function(ok, data)
		if ok then
			set_profile(ok, data)
			M.account.name = name
			local lp = device.load(); lp.name = name; device.save(lp)
			events.emit("rastar:profile", M.profile)
		end
		cb(ok, data)
	end)
end

function M.get_profile(cb)
	cb = cb or noop
	rastar.get_profile(function(ok, p)
		if ok then set_profile(ok, p); events.emit("rastar:profile", M.profile) end
		cb(ok, p)
	end)
end

-- ───────────────────────────── currency ─────────────────────────────────
function M.refresh_currency(cb)
	cb = cb or noop
	rastar.get_currency(M.currency.key, function(ok, data)
		if ok and type(data) == "table" then
			M.currency.id = data.currencyId or data.id or M.currency.id
			M.currency.value = data.value or 0
			M.currency.name = (data.currency and data.currency.name) or M.currency.name
		end
		events.emit("rastar:currency", M.currency)
		cb(ok, M.currency)
	end)
end

function M.add_coins(amount, cb)
	cb = cb or noop
	if not M.currency.id then return M.refresh_currency(function() M._mutate_currency("add", amount, cb) end) end
	M._mutate_currency("add", amount, cb)
end

function M.spend_coins(amount, cb)
	cb = cb or noop
	if not M.currency.id then return cb(false, "currency not ready") end
	M._mutate_currency("use", amount, cb)
end

function M._mutate_currency(kind, amount, cb)
	if not M.currency.id then return cb(false, "currency not ready") end
	local fn = (kind == "add") and rastar.add_currency or rastar.use_currency
	fn(M.currency.id, amount, function(ok, data)
		if ok and type(data) == "table" and data.value ~= nil then
			M.currency.value = data.value
		elseif ok then
			M.currency.value = M.currency.value + (kind == "add" and amount or -amount)
		end
		events.emit("rastar:currency", M.currency)
		cb(ok, M.currency)
	end)
end

-- ───────────────────────────── energy ───────────────────────────────────
function M.refresh_energy(cb)
	cb = cb or noop
	api.get_energies_key(R.energy_key, nil, function(ok, data)
		if ok and type(data) == "table" then
			M.energy.value = data.value or data.amount or data.current or M.energy.value
			M.energy.max = data.max or data.capacity or data.maxValue or M.energy.max
		end
		events.emit("rastar:energy", M.energy)
		cb(ok, M.energy)
	end)
end

function M.use_energy(amount, cb)
	cb = cb or noop
	api.post_energies_use({ key = R.energy_key, value = amount or 1 }, function(ok, data)
		if ok then M.refresh_energy() end
		cb(ok, data)
	end)
end

-- ───────────────────────────── leaderboard / score ──────────────────────
function M.ensure_leaderboard(cb)
	cb = cb or noop
	if M.leaderboard.id then return cb(true, M.leaderboard) end
	rastar.get_leaderboard_by_key(M.leaderboard.key, function(ok, lb)
		if ok and type(lb) == "table" then
			M.leaderboard.id = lb.id
			M.leaderboard.calc = lb.eventCalculationType
			M.leaderboard.name = lb.name
		else
			-- fall back to the first active board so the screen still works
			rastar.get_active_leaderboards(function(ok2, boards)
				if ok2 and type(boards) == "table" and boards[1] then
					M.leaderboard.id = boards[1].id
					M.leaderboard.name = boards[1].name
				end
				events.emit("rastar:leaderboard_info", M.leaderboard)
				cb(M.leaderboard.id ~= nil, M.leaderboard)
			end)
			return
		end
		events.emit("rastar:leaderboard_info", M.leaderboard)
		cb(true, M.leaderboard)
	end)
end

-- Submit a match score through every relevant pipeline (leaderboard + games +
-- analytics event). cb fires with the leaderboard registration result.
function M.submit_score(score, meta, cb)
	cb = cb or noop
	meta = meta or { game = "quiz_online" }

	-- analytics event (feeds event-based boards / stats)
	rastar.send_event("quiz:score", score, meta, noop)
	-- per-game score record (games module; needs a real game_id)
	rastar.send_score(score, noop)

	-- primary: direct leaderboard registration
	M.ensure_leaderboard(function(ok)
		if ok and M.leaderboard.id then
			rastar.register_score(M.leaderboard.id, score, meta, function(ok2, res)
				events.emit("rastar:score_submitted", ok2, res)
				cb(ok2, res)
			end)
		else
			cb(false, "no leaderboard")
		end
	end)
end

function M.report_result(result, cb) -- "Win" | "Lose" | "Draw"
	rastar.send_result(result, cb or noop)
end

function M.increment_play(cb)
	rastar.increment_play_count(cb or noop)
end

function M.leaderboard_top(page, limit, cb)
	cb = cb or noop
	M.ensure_leaderboard(function(ok)
		if not ok or not M.leaderboard.id then return cb(false, "no leaderboard") end
		rastar.get_leaderboard_scores(M.leaderboard.id, page or 1, limit or 20, cb)
	end)
end

function M.my_rank(cb)
	cb = cb or noop
	M.ensure_leaderboard(function(ok)
		if not ok or not M.leaderboard.id then return cb(false, "no leaderboard") end
		rastar.get_my_rank(M.leaderboard.id, cb)
	end)
end

-- ───────────────────────────── content subsystems ───────────────────────
-- (thin pass-throughs; the screens use these, the full api is on M.api)
function M.avatars(cb)            api.get_avatars(nil, cb or noop) end
function M.my_avatars(cb)         api.get_avatars_mine(nil, cb or noop) end
function M.buy_avatar(id, cb)     api.post_avatars_buy(id, nil, cb or noop) end

function M.shops(cb)              api.get_shops(nil, cb or noop) end
function M.shop(id, cb)           api.get_shops_by_id(id, nil, cb or noop) end

function M.tasks(cb)              api.get_tasks(nil, cb or noop) end
function M.claim_task(id, cb)     api.post_tasks_claim_prize(id, nil, cb or noop) end

function M.streaks(cb)            api.get_streaks(nil, cb or noop) end
function M.trigger_daily(cb)      api.post_streaks_trigger(R.daily_streak_key, nil, cb or noop) end

function M.chance_games(cb)       api.get_chance_game_all(nil, cb or noop) end
function M.play_chance(id, cb)    api.get_chance_game_play(id, nil, cb or noop) end

function M.friends(cb)            api.get_friends_list(nil, cb or noop) end
function M.friend_requests(cb)    api.get_friends_requests_received(nil, cb or noop) end
function M.add_friend(user_id, cb) api.post_friends_request({ userId = user_id }, cb or noop) end
function M.accept_friend(user_id, cb) api.post_friends_accept({ userId = user_id }, cb or noop) end

function M.clans(cb)              api.get_clans(nil, cb or noop) end
function M.join_clan(id, cb)      api.post_clans_join(id, nil, cb or noop) end

function M.gifts(cb)              api.get_gifts(nil, cb or noop) end
function M.redeem_gift(code, cb)  api.post_gifts_redeem({ code = code }, cb or noop) end

function M.prizes(cb)             api.get_prizes(nil, cb or noop) end
function M.claim_prize(id, cb)    api.post_prizes_claim(id, nil, cb or noop) end

function M.search_users(q, cb)    rastar.search_users(q, cb or noop) end

-- arbitrary cloud key/value (match history, settings, ...)
function M.save_data(key, value, cb) api.post_user_data({ key = key, value = value }, cb or noop) end
function M.load_data(key, cb)        api.get_user_data_key(key, nil, cb or noop) end

-- remote config / feature flags
function M.refresh_global_vars(cb)
	cb = cb or noop
	api.get_global_variables_all(nil, function(ok, data)
		if ok then events.emit("rastar:global_vars", data) end
		cb(ok, data)
	end)
end

return M
