-- Matchmaking: connect to the Colyseus room and wait for an opponent. Online
-- mode waits for a human (the server spawns a bot after a timeout); bot mode
-- requests a bot immediately. Transitions to the game screen once two players
-- are present.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local screen         = require "modules.screen"
local common         = require "screens.common"
local net            = require "modules.net"
local device         = require "modules.device"
local rastar_service = require "modules.rastar_service"

local M = {}
local L, status_label, elapsed, active, going, vs_you, vs_opp, opp_name

local function count_players(snap)
	local n = 0
	if snap and snap.players then for _ in pairs(snap.players) do n = n + 1 end end
	return n
end

local function go_to_game()
	if going or not active then return end
	going = true
	ui.set_text(status_label, "حریف پیدا شد!")
	timer.delay(0.7, false, function()
		if active then screen.show("game") end
	end)
end

function M.enter(g, params)
	L = common.listeners()
	elapsed, active, going = 0, true, false
	local mode = (params and params.mode) or "online"

	common.header(g, mode == "bot" and "تمرین با ربات" or "جستجوی حریف", function()
		net.disconnect(); screen.show("hub")
	end)

	-- VS panels
	vs_you = common.panel({ parent = g, x = ui.W / 2 - 150, y = ui.H / 2 + 30, w = 220, h = 200, color = theme.color.panel })
	ui.box({ parent = vs_you, x = 0, y = 30, w = 80, h = 80, color = theme.color.accent, texture = theme.img.circle })
	local nm = rastar_service.account.name or device.load().name or "تو"
	ui.text({ parent = vs_you, x = 0, y = -54, text = nm, font = theme.font.md, color = theme.color.text })

	ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 + 30, text = "VS", font = theme.font.xl, color = theme.color.gold })

	vs_opp = common.panel({ parent = g, x = ui.W / 2 + 150, y = ui.H / 2 + 30, w = 220, h = 200, color = theme.color.panel_dark })
	local q = ui.box({ parent = vs_opp, x = 0, y = 30, w = 80, h = 80, color = theme.color.panel_light, texture = theme.img.circle })
	ui.pulse(q, 0.08, 0.8)
	ui.text({ parent = vs_opp, x = 0, y = 30, text = "؟", font = theme.font.xl, color = theme.color.text_dim })
	opp_name = ui.text({ parent = vs_opp, x = 0, y = -54, text = "در انتظار...", font = theme.font.sm, color = theme.color.text_dim })

	status_label = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 - 130, text = "در حال اتصال...",
		font = theme.font.md, color = theme.color.text })

	-- controls
	if mode == "online" then
		ui.button({ parent = g, x = ui.W / 2, y = ui.H / 2 - 200, w = 240, h = 56, text = "بازی با ربات",
			font = theme.font.sm, color = theme.color.panel_light, text_color = theme.color.text,
			on_click = function() net.send_ready() end })
	end

	-- network events
	L.on("net:connected", function()
		if status_label then ui.set_text(status_label, mode == "bot" and "آماده‌سازی ربات..." or "در جستجوی حریف...") end
		if mode == "bot" then net.send_ready() end
	end)
	L.on("net:error", function(err)
		ui.toast("اتصال ناموفق: سرور realtime روشن است؟", "error")
		active = false
		timer.delay(1.4, false, function() screen.show("hub") end)
	end)
	L.on("net:state", function(snap)
		if count_players(snap) >= 2 then
			if snap.opp and opp_name then
				ui.set_text(opp_name, snap.opp.name or "حریف")
				gui.set_color(opp_name, theme.color.text)
			end
			go_to_game()
		end
	end)
	L.on("net:phase", function(phase)
		if phase ~= "WAITING_FOR_PLAYERS" then go_to_game() end
	end)

	-- connect
	local local_profile = device.load()
	net.connect({
		name = rastar_service.account.name or local_profile.name or "بازیکن",
		deviceId = rastar_service.account.device_id or local_profile.device_id,
		avatarId = "",
	})
end

function M.update(dt)
	elapsed = elapsed + dt
end

function M.leave()
	active = false
	if L then L.clear() end
end

return M
