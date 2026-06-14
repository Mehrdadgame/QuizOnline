-- Splash / boot screen. Shows the animated logo, then either silently
-- re-logs-in a returning player and goes to the hub, or opens the login
-- screen for a first-time player. Rastar login is fired non-blocking — the
-- realtime game does not depend on it.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local screen         = require "modules.screen"
local device         = require "modules.device"
local rastar_service = require "modules.rastar_service"

local M = {}
local t, advanced

function M.enter(g, params)
	t, advanced = 0, false

	local disc = ui.box({ parent = g, x = ui.W / 2, y = ui.H / 2 + 40, w = 260, h = 260,
		color = theme.color.accent, texture = theme.img.circle })
	ui.pop_in(disc, 0.5, 0.05)
	ui.pulse(disc, 0.05, 1.5)

	local mark = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 + 40, text = "؟",
		font = theme.font.xl, color = theme.color.on_accent, scale = 2.6 })
	ui.pop_in(mark, 0.5, 0.18)

	local title = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 - 150,
		text = "کوییز آنلاین", font = theme.font.xl, color = theme.color.text })
	ui.slide_in(title, 0, -24, 0.5, 0.25)

	local sub = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 - 200,
		text = "نبرد دانش، هم‌زمان", font = theme.font.sm, color = theme.color.text_dim })
	ui.slide_in(sub, 0, -14, 0.5, 0.4)

	local dots = ui.text({ parent = g, x = ui.W / 2, y = 70, text = "در حال اتصال...",
		font = theme.font.sm, color = theme.color.text_dim })
	ui.slide_in(dots, 0, 10, 0.5, 0.6)
end

function M.update(dt)
	if advanced then return end
	t = t + dt
	if t < 1.5 then return end
	advanced = true

	local profile = device.load()
	if profile.name and #profile.name > 0 then
		rastar_service.login(profile.name) -- async, non-blocking
		screen.show("hub")
	else
		screen.show("login")
	end
end

return M
