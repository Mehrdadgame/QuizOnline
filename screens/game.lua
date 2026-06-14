-- The quiz battle. Renders the server-authoritative state across every phase
-- (WAITING → SHOW_QUESTION → ANSWER_PHASE → RESOLUTION_PHASE → GAME_OVER),
-- runs a local skew-free countdown, and forwards answers / skills.
local ui       = require "modules.ui"
local theme    = require "modules.theme"
local screen   = require "modules.screen"
local common   = require "screens.common"
local net      = require "modules.net"
local protocol = require "modules.protocol"

local P = protocol.PHASE
local M = {}

local L, you, opp, round_label, cat_label, timer_bar, timer_text, q_label, banner
local options = {}    -- [i] = { btn=button }
local skills = {}     -- [i] = { btn=button, id=skillId }
local selected        -- 1-based index I picked this round
local removed_5050     -- { [optionIndex]=true }
local cur_phase
local phase_elapsed, phase_total
local prev = {}        -- previous hp/score for delta floaters
local ended

-- ───────────────────────────── option visuals ───────────────────────────
local function option_color(i, snap)
	local phase = snap.phase
	local correct = (snap.correctIndex or -1) + 1 -- 1-based, or 0 if hidden
	if removed_5050 and removed_5050[i] then
		return theme.color.panel_dark, 0.35
	end
	if phase == P.RESOLUTION or phase == P.GAME_OVER then
		if i == correct then return theme.color.success, 1 end
		if selected == i then return theme.color.danger, 1 end
		return theme.color.option, 0.6
	end
	if selected == i then return theme.color.accent, 1 end
	return theme.color.option, 1
end

local function refresh_options(snap)
	for i = 1, 4 do
		local o = options[i]
		if o then
			local txt = snap.options[i] or ""
			ui.set_text(o.btn.label, txt)
			local col, a = option_color(i, snap)
			local c = vmath.vector4(col.x, col.y, col.z, a)
			gui.set_color(o.btn.root, c)
			o.btn.base_color = c
			-- only clickable during ANSWER phase, not yet answered, not removed
			local clickable = (snap.phase == P.ANSWER) and (not selected)
				and not (removed_5050 and removed_5050[i])
			o.btn.enabled = clickable
		end
	end
end

-- ───────────────────────────── pick / skills ────────────────────────────
function M.pick(i)
	local snap = net.state
	if not snap or snap.phase ~= P.ANSWER or selected then return end
	if removed_5050 and removed_5050[i] then return end
	selected = i
	net.send_answer(i - 1) -- server is 0-based
	if snap then refresh_options(snap) end
	if you and you.panel then ui.scale(you.panel, 1.04, 0.12, 0, function() if you and you.panel then ui.scale(you.panel, 1.0, 0.12) end end) end
end

local function use_skill(id)
	net.use_skill(id)
end

local function refresh_skills(snap)
	local mine = snap.mine
	local charged = mine and (mine.charge or 0) >= 100
	local usable = charged and (snap.phase == P.SHOW or snap.phase == P.ANSWER)
	for _, s in ipairs(skills) do
		ui.set_enabled(s.btn, usable)
	end
end

-- ───────────────────────────── dynamic render ───────────────────────────
local function set_bar(bar, frac) if bar then bar.set(frac, true) end end

local function render(snap)
	if not snap then return end

	if round_label then ui.set_text(round_label, "دور " .. ui.fa_num(snap.round or 0) .. " از " .. ui.fa_num(snap.totalRounds or 0)) end
	if cat_label then ui.set_text(cat_label, snap.category or "") end
	if q_label then ui.set_text(q_label, (snap.questionText and snap.questionText ~= "") and snap.questionText or " ") end

	local mine, o = snap.mine, snap.opp

	if mine and you then
		ui.set_text(you.name, mine.name or "تو")
		ui.set_text(you.score, ui.fa_num(mine.score or 0))
		set_bar(you.hp, (mine.hp or 0) / 100)
		set_bar(you.charge, (mine.charge or 0) / 100)
		you.badge_skill(mine.activeSkill, mine.frozen)
		-- score floater
		if prev.you_score and (mine.score or 0) > prev.you_score and mine.roundPoints and mine.roundPoints > 0 then
			ui.float_text(you.panel, "+" .. ui.fa_num(mine.roundPoints), 0, 10, theme.color.gold)
		end
		-- damage taken
		if prev.you_hp and (mine.hp or 0) < prev.you_hp then
			ui.float_text(you.panel, "-" .. ui.fa_num(prev.you_hp - (mine.hp or 0)), 0, -10, theme.color.danger)
			if you.panel then ui.shake(you.panel, 8, 0.35) end
		end
		prev.you_score, prev.you_hp = mine.score or 0, mine.hp or 0
	end

	if o and opp then
		ui.set_text(opp.name, o.name or "حریف")
		ui.set_text(opp.score, ui.fa_num(o.score or 0))
		set_bar(opp.hp, (o.hp or 0) / 100)
		gui.set_enabled(opp.answered, o.answered == true)
		opp.badge_skill(o.activeSkill, o.frozen)
		if prev.opp_hp and (o.hp or 0) < prev.opp_hp then
			ui.float_text(opp.panel, "-" .. ui.fa_num(prev.opp_hp - (o.hp or 0)), 0, -10, theme.color.danger)
		end
		prev.opp_hp = o.hp or 0
	end

	refresh_options(snap)
	refresh_skills(snap)
end

-- ───────────────────────────── phase handling ───────────────────────────
local function set_banner(text, color)
	if not banner then return end
	ui.set_text(banner, text or "")
	gui.set_color(banner, color or theme.color.text)
	gui.set_scale(banner, vmath.vector3(0.8, 0.8, 1))
	ui.scale(banner, 1.0, 0.3)
	ui.fade(banner, 1, 0.2)
end

local function on_phase(phase, prev_phase)
	cur_phase = phase
	phase_elapsed = 0
	phase_total = (net.state and net.state.phaseDuration or 0) / 1000

	if phase == P.WAITING then
		set_banner("آماده‌باش...", theme.color.warning)
	elseif phase == P.SHOW then
		set_banner("سؤال را بخوان", theme.color.accent2)
		if q_label then ui.pop_in(q_label, 0.4) end
	elseif phase == P.ANSWER then
		set_banner("پاسخ بده!", theme.color.success)
		if banner then ui.fade(banner, 0, 0.4, 0.6) end
		if timer_bar then gui.set_color(timer_bar.fill, theme.color.accent2) end
	elseif phase == P.RESOLUTION then
		local snap = net.state
		local mine = snap and snap.mine
		if mine and mine.lastCorrect then
			set_banner("درست!", theme.color.success)
		elseif mine and mine.answered then
			set_banner("غلط!", theme.color.danger)
			if q_label then ui.shake(q_label, 8, 0.4) end
		else
			set_banner("زمان تمام شد", theme.color.text_dim)
		end
	elseif phase == P.GAME_OVER then
		if not ended then
			ended = true
			timer.delay(1.2, false, function()
				if not M._left then screen.show("result", { snapshot = net.state }) end
			end)
		end
	end
	if net.state then render(net.state) end
end

local function on_round(round)
	selected = nil
	removed_5050 = nil
end

-- ───────────────────────────── build ────────────────────────────────────
local function build_player_panel(g, x, mirror, is_you)
	local panel = common.panel({ parent = g, x = x, y = ui.H - 70, w = 300, h = 96, color = is_you and theme.color.panel or theme.color.panel_dark })
	local av = ui.box({ parent = panel, x = (mirror and -110 or 110), y = 18, w = 48, h = 48,
		color = is_you and theme.color.accent or theme.color.violet, texture = theme.img.circle })
	local name = ui.text({ parent = panel, x = (mirror and -76 or 76), y = 22, text = is_you and "تو" or "حریف",
		font = theme.font.sm, color = theme.color.text, pivot = mirror and gui.PIVOT_W or gui.PIVOT_E })
	local score = ui.text({ parent = panel, x = (mirror and 120 or -120), y = 22, text = "۰",
		font = theme.font.lg, color = theme.color.gold, pivot = mirror and gui.PIVOT_E or gui.PIVOT_W })
	local hp = ui.bar({ parent = panel, x = 0, y = -10, w = 260, h = 14, fill = theme.color.hp, track = theme.color.hp_track })
	hp.set(1, false)
	local charge
	if is_you then
		charge = ui.bar({ parent = panel, x = 0, y = -32, w = 260, h = 8, fill = theme.color.charge, track = theme.color.charge_track })
		charge.set(0, false)
	end
	local answered = ui.box({ parent = panel, x = (mirror and 120 or -120), y = -10, w = 20, h = 20,
		color = theme.color.success, texture = theme.img.circle })
	gui.set_enabled(answered, false)
	local badge = ui.text({ parent = panel, x = 0, y = 40, text = "", font = theme.font.sm, color = theme.color.accent2 })
	local function badge_skill(active, frozen)
		local t = ""
		if frozen then t = "یخ‌زده"
		elseif active == "shield" then t = "سپر فعال"
		elseif active == "double" then t = "امتیاز دوبل"
		elseif active == "fiftyfifty" then t = "۵۰:۵۰"
		elseif active == "freeze_cast" then t = "انجماد!"
		elseif active == "shield_break" then t = "سپر شکست" end
		ui.set_text(badge, t)
	end
	return { panel = panel, name = name, score = score, hp = hp, charge = charge, answered = answered, badge_skill = badge_skill }
end

function M.enter(g, params)
	L = common.listeners()
	options, skills = {}, {}
	selected, removed_5050, ended, M._left = nil, nil, false, false
	prev = {}
	phase_elapsed, phase_total = 0, 0

	you = build_player_panel(g, 165, true, true)
	opp = build_player_panel(g, ui.W - 165, false, false)

	round_label = ui.text({ parent = g, x = ui.W / 2, y = ui.H - 40, text = "دور", font = theme.font.sm, color = theme.color.text })
	cat_label = ui.text({ parent = g, x = ui.W / 2, y = ui.H - 66, text = "", font = theme.font.sm, color = theme.color.text_dim })

	-- timer bar
	timer_bar = ui.bar({ parent = g, x = ui.W / 2, y = ui.H - 92, w = 360, h = 10, fill = theme.color.accent2, track = theme.color.charge_track })
	timer_bar.set(1, false)
	timer_text = ui.text({ parent = g, x = ui.W / 2, y = ui.H - 92, text = "", font = theme.font.sm, color = theme.color.text })

	-- question card
	local qcard = common.panel({ parent = g, x = ui.W / 2, y = ui.H / 2 + 80, w = ui.W - 120, h = 150, color = theme.color.panel })
	q_label = ui.text({ parent = qcard, x = 0, y = 0, text = " ", font = theme.font.lg, color = theme.color.text,
		width = ui.W - 180, line_break = true })

	-- 2x2 options grid
	local ow, oh, gap = 380, 74, 18
	local cx = { ui.W / 2 - ow / 2 - gap / 2, ui.W / 2 + ow / 2 + gap / 2 }
	local cy = { ui.H / 2 - 90, ui.H / 2 - 90 - oh - gap }
	for i = 1, 4 do
		local col = ((i - 1) % 2) + 1
		local row = math.floor((i - 1) / 2) + 1
		local b = ui.button({ parent = g, x = cx[col], y = cy[row], w = ow, h = oh, text = "",
			font = theme.font.md, color = theme.color.option, text_color = theme.color.text,
			on_click = (function(idx) return function() M.pick(idx) end end)(i) })
		b.enabled = false
		options[i] = { btn = b }
	end

	-- skill bar
	local sn = #protocol.SKILL_LIST
	local sw = 150
	local sgap = 12
	local sx0 = ui.W / 2 - ((sn - 1) * (sw + sgap)) / 2
	for i, s in ipairs(protocol.SKILL_LIST) do
		local color = theme.color[s.color] or theme.color.accent
		local b = ui.button({ parent = g, x = sx0 + (i - 1) * (sw + sgap), y = 48, w = sw, h = 60,
			text = s.label, font = theme.font.sm, color = theme.color.panel_light, text_color = theme.color.text,
			on_click = (function(id) return function() use_skill(id) end end)(s.id) })
		ui.box({ parent = b.root, x = sw / 2 - 22, y = 0, w = 22, h = 22, color = color, texture = theme.img.circle })
		ui.set_enabled(b, false)
		skills[i] = { btn = b, id = s.id }
	end

	banner = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 - 8, text = "", font = theme.font.xl, color = theme.color.text })
	gui.set_color(banner, vmath.vector4(1, 1, 1, 0))

	-- events
	L.on("net:state", render)
	L.on("net:phase", on_phase)
	L.on("net:round", on_round)
	L.on("net:skill5050", function(data)
		removed_5050 = {}
		for _, idx in ipairs(data.removed or {}) do removed_5050[idx + 1] = true end -- 0-based -> 1-based
		if net.state then refresh_options(net.state) end
		ui.toast("دو گزینه غلط حذف شد", "success")
	end)
	L.on("net:emote", function(m) ui.toast("حریف: ایموجی " .. tostring(m and m.id or ""), "info") end)
	L.on("net:leave", function()
		if not ended and not M._left then ui.toast("اتصال قطع شد", "error"); timer.delay(1.0, false, function() screen.show("hub") end) end
	end)

	-- prime from current state
	if net.state then
		cur_phase = net.state.phase
		phase_total = (net.state.phaseDuration or 0) / 1000
		render(net.state)
		on_phase(net.state.phase, nil)
	end
end

function M.on_input(action_id, action)
	if action.pressed then
		for i = 1, 4 do
			if action_id == hash("key_" .. i) then M.pick(i); return true end
		end
	end
	return false
end

function M.update(dt)
	if cur_phase ~= P.ANSWER then
		if timer_text then ui.set_text(timer_text, "") end
		return
	end
	phase_elapsed = phase_elapsed + dt
	local left = math.max(0, (phase_total or 0) - phase_elapsed)
	local frac = phase_total > 0 and (left / phase_total) or 0
	if timer_bar then timer_bar.set(frac, false) end
	if timer_text then ui.set_text(timer_text, ui.fa_num(math.ceil(left))) end
	if timer_bar and frac < 0.25 then gui.set_color(timer_bar.fill, theme.color.danger) end
end

function M.leave()
	M._left = true
	if L then L.clear() end
end

return M
