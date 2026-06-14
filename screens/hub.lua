-- Home hub: identity + wallet, the big PLAY actions, and the menu into every
-- Rastar-powered subsystem (leaderboard, shop, tasks/daily, friends, profile).
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local screen         = require "modules.screen"
local common         = require "screens.common"
local rastar_service = require "modules.rastar_service"

local M = {}
local L
local coin_chip, energy_chip, name_label, avatar

local function name_color(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + s:byte(i)) % 360 end
	local palette = { theme.color.accent, theme.color.accent2, theme.color.violet, theme.color.gold, theme.color.success }
	return palette[(h % #palette) + 1]
end

local function refresh_wallet()
	if coin_chip then ui.set_text(coin_chip.label, ui.fa_num(rastar_service.currency.value or 0)) end
	if energy_chip then
		local e = rastar_service.energy.value
		ui.set_text(energy_chip.label, e and ui.fa_num(e) or "—")
	end
end

local function refresh_identity()
	local nm = rastar_service.account.name or "بازیکن"
	if name_label then ui.set_text(name_label, nm) end
	if avatar then gui.set_color(avatar, name_color(nm)) end
end

function M.enter(g, params)
	L = common.listeners()

	-- ── top bar: avatar + name + wallet ──
	avatar = ui.box({ parent = g, x = 70, y = ui.H - 56, w = 72, h = 72,
		color = theme.color.accent, texture = theme.img.circle })
	ui.pop_in(avatar, 0.3)
	ui.text({ parent = avatar, x = 0, y = 0, text = "★", font = theme.font.lg, color = theme.color.on_accent })
	name_label = ui.text({ parent = g, x = 120, y = ui.H - 46, text = rastar_service.account.name or "بازیکن",
		font = theme.font.md, color = theme.color.text, pivot = gui.PIVOT_W })
	ui.text({ parent = g, x = 120, y = ui.H - 72, text = "خوش آمدی", font = theme.font.sm,
		color = theme.color.text_dim, pivot = gui.PIVOT_W })

	coin_chip = common.chip({ parent = g, x = ui.W - 80, y = ui.H - 40, w = 130, dot = theme.color.gold, text = "—", pivot = gui.PIVOT_CENTER })
	energy_chip = common.chip({ parent = g, x = ui.W - 220, y = ui.H - 40, w = 120, dot = theme.color.accent2, text = "—", pivot = gui.PIVOT_CENTER })

	-- ── center: play ──
	local play = ui.button({ parent = g, x = ui.W / 2, y = ui.H / 2 + 50, w = 360, h = 110,
		text = "بازی آنلاین", font = theme.font.xl, color = theme.color.accent,
		on_click = function() screen.show("matchmaking", { mode = "online" }) end })
	ui.pop_in(play.root, 0.4, 0.05)
	ui.pulse(play.root, 0.03, 1.6)

	local bot = ui.button({ parent = g, x = ui.W / 2, y = ui.H / 2 - 40, w = 280, h = 64,
		text = "تمرین با ربات", font = theme.font.md, color = theme.color.panel_light, text_color = theme.color.text,
		on_click = function() screen.show("matchmaking", { mode = "bot" }) end })
	ui.pop_in(bot.root, 0.4, 0.12)

	-- ── bottom menu grid ──
	local items = {
		{ "لیدربورد", "leaderboard", theme.color.gold },
		{ "فروشگاه", "shop", theme.color.success },
		{ "ماموریت‌ها", "tasks", theme.color.warning },
		{ "دوستان", "social", theme.color.accent2 },
		{ "پروفایل", "profile", theme.color.violet },
	}
	local n = #items
	local gap = 14
	local bw = (ui.W - 80 - gap * (n - 1)) / n
	local x0 = 40 + bw / 2
	for i, it in ipairs(items) do
		local b = ui.button({ parent = g, x = x0 + (i - 1) * (bw + gap), y = 70, w = bw, h = 80,
			text = it[1], font = theme.font.sm, color = theme.color.panel, text_color = theme.color.text,
			on_click = function() screen.show(it[2]) end })
		-- colored dot accent on each tile
		ui.box({ parent = b.root, x = 0, y = 18, w = 18, h = 18, color = it[3], texture = theme.img.circle })
		ui.pop_in(b.root, 0.3, 0.05 * i)
	end

	-- ── live updates ──
	L.on("rastar:currency", refresh_wallet)
	L.on("rastar:energy", refresh_wallet)
	L.on("rastar:login", function() refresh_identity(); refresh_wallet() end)
	L.on("rastar:profile", refresh_identity)

	refresh_identity()
	refresh_wallet()
	-- pull fresh values if already logged in
	if rastar_service.is_logged_in() then
		rastar_service.refresh_currency()
		rastar_service.refresh_energy()
	end
end

function M.leave()
	if L then L.clear() end
end

return M
