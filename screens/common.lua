-- Shared screen building blocks: headers, panels, list rows, chips, loading /
-- empty states, and an event-listener lifecycle helper (screens must unsubscribe
-- on leave so callbacks never touch deleted nodes).
local ui     = require "modules.ui"
local theme  = require "modules.theme"
local events = require "modules.events"

local C = {}

-- listener lifecycle: local L = common.listeners() ; L.on("ev", fn) ; L.clear()
function C.listeners()
	local L = { items = {} }
	function L.on(name, fn) events.on(name, fn); table.insert(L.items, { name, fn }) end
	function L.clear() for _, it in ipairs(L.items) do events.off(it[1], it[2]) end; L.items = {} end
	return L
end

-- top header: title + optional back button (top-right for RTL).
function C.header(g, title, on_back)
	ui.text({ parent = g, x = ui.W / 2, y = ui.H - 44, text = title, font = theme.font.lg, color = theme.color.text })
	if on_back ~= false then
		ui.button({ parent = g, x = ui.W - 80, y = ui.H - 44, w = 120, h = 50,
			text = "بازگشت", font = theme.font.sm, color = theme.color.panel_light,
			text_color = theme.color.text, on_click = function()
				if type(on_back) == "function" then on_back()
				else require("modules.screen").show("hub") end
			end })
	end
end

-- a rounded panel
function C.panel(o)
	return ui.box({ parent = o.parent, x = o.x, y = o.y, w = o.w, h = o.h,
		color = o.color or theme.color.panel, texture = theme.img.card, slice = theme.slice.card, alpha = o.alpha })
end

-- a small pill chip with a colored dot + value (coins, energy, rank...)
function C.chip(o)
	local root = ui.box({ parent = o.parent, x = o.x, y = o.y, w = o.w or 120, h = o.h or 46,
		color = theme.color.panel_dark, texture = theme.img.card, slice = theme.slice.card, pivot = o.pivot })
	local w = o.w or 120
	ui.box({ parent = root, x = w / 2 - 26, y = 0, w = 26, h = 26,
		color = o.dot or theme.color.gold, texture = theme.img.circle })
	local label = ui.text({ parent = root, x = -8, y = 0, text = o.text or "—",
		font = theme.font.sm, color = theme.color.text, pivot = gui.PIVOT_E })
	return { root = root, label = label }
end

-- a horizontal list row card
function C.row(o)
	local root = ui.box({ parent = o.parent, x = ui.W / 2, y = o.y, w = o.w or (ui.W - 80), h = o.h or 70,
		color = o.color or theme.color.panel, texture = theme.img.card, slice = theme.slice.card })
	ui.pop_in(root, 0.28, o.delay or 0)
	if o.rank then
		ui.box({ parent = root, x = (o.w or (ui.W - 80)) / 2 - 36, y = 0, w = 46, h = 46,
			color = o.rank_color or theme.color.accent, texture = theme.img.circle })
		ui.text({ parent = root, x = (o.w or (ui.W - 80)) / 2 - 36, y = 0, text = ui.fa_num(o.rank),
			font = theme.font.md, color = theme.color.on_accent })
	end
	if o.title then
		ui.text({ parent = root, x = (o.w or (ui.W - 80)) / 2 - 76, y = o.sub and 12 or 0, text = o.title,
			font = theme.font.md, color = theme.color.text, pivot = gui.PIVOT_E })
	end
	if o.sub then
		ui.text({ parent = root, x = (o.w or (ui.W - 80)) / 2 - 76, y = -14, text = o.sub,
			font = theme.font.sm, color = theme.color.text_dim, pivot = gui.PIVOT_E })
	end
	if o.right then
		ui.text({ parent = root, x = -(o.w or (ui.W - 80)) / 2 + 24, y = 0, text = o.right,
			font = theme.font.md, color = o.right_color or theme.color.gold, pivot = gui.PIVOT_W })
	end
	return root
end

-- normalize a possibly-wrapped API response into a plain array
function C.aslist(data)
	if type(data) ~= "table" then return {} end
	if type(data.items) == "table" then return data.items end
	if type(data.results) == "table" then return data.results end
	if type(data.data) == "table" then return data.data end
	if type(data.list) == "table" then return data.list end
	return data
end

function C.loading(g, text)
	local n = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2, text = text or "در حال بارگذاری...",
		font = theme.font.md, color = theme.color.text_dim })
	gui.animate(n, "color.w", 0.3, gui.EASING_INOUTSINE, 0.6, 0, nil, gui.PLAYBACK_LOOP_PINGPONG)
	return n
end

function C.empty(g, text)
	return ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2, text = text or "چیزی نیست",
		font = theme.font.md, color = theme.color.text_dim })
end

return C
