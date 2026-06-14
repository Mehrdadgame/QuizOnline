-- Lightweight screen manager. Each screen is a module under /screens with:
--   enter(group, params)   build nodes under `group` (a ui.group at origin)
--   update(dt)             optional per-frame
--   on_input(action_id, a) optional (ui buttons are handled centrally first)
--   on_message(id,msg,s)   optional
--   leave()                optional cleanup (timers, listeners)
-- Navigation: require this module and call screen.show("name", params).
local ui = require "modules.ui"

local M = { current = nil, name = nil, group = nil }

local SCREENS = {
	splash      = "screens.splash",
	login       = "screens.login",
	hub         = "screens.hub",
	matchmaking = "screens.matchmaking",
	game        = "screens.game",
	result      = "screens.result",
	leaderboard = "screens.leaderboard",
	shop        = "screens.shop",
	profile     = "screens.profile",
	tasks       = "screens.tasks",
	social      = "screens.social",
}

function M.show(name, params)
	local path = SCREENS[name]
	if not path then print("[screen] unknown screen: " .. tostring(name)); return end
	local mod = require(path)

	-- tear down current
	if M.current and M.current.leave then pcall(M.current.leave) end
	ui.reset_buttons()
	local old = M.group

	-- new group on the "ui" layer
	local g = ui.group({ layer = "ui" })
	M.group = g
	M.current = mod
	M.name = name

	local ok, err = pcall(function() if mod.enter then mod.enter(g, params or {}) end end)
	if not ok then print("[screen] enter('" .. name .. "') error: " .. tostring(err)) end

	-- transition in: fade + slight slide up
	gui.set_color(g, vmath.vector4(1, 1, 1, 0))
	gui.set_position(g, vmath.vector3(0, -24, 0))
	ui.fade(g, 1, 0.22)
	ui.move(g, vmath.vector3(0, 0, 0), 0.3, 0, nil, gui.EASING_OUTCUBIC)

	-- transition out + delete old
	if old then
		ui.fade(old, 0, 0.16, 0, function()
			if old then gui.delete_node(old) end
		end)
	end
end

function M.on_input(action_id, action)
	if ui.on_input(action_id, action) then return true end
	if M.current and M.current.on_input then return M.current.on_input(action_id, action) end
	return false
end

function M.update(dt)
	if M.current and M.current.update then M.current.update(dt) end
end

function M.on_message(message_id, message, sender)
	if M.current and M.current.on_message then M.current.on_message(message_id, message, sender) end
end

return M
