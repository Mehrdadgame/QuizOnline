-- Social. Friends list + clans list with a join action — exercising the
-- friends and clans modules.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local common         = require "screens.common"
local rastar_service = require "modules.rastar_service"

local M = {}
local L, active

local function column_title(g, x, text)
	ui.text({ parent = g, x = x, y = ui.H - 110, text = text, font = theme.font.md, color = theme.color.text })
end

function M.enter(g, params)
	L = common.listeners()
	active = true
	common.header(g, "دوستان و کلن‌ها")

	column_title(g, ui.W * 0.27, "دوستان")
	column_title(g, ui.W * 0.73, "کلن‌ها")

	-- friends (right column visually, list on left half)
	local loadingF = ui.text({ parent = g, x = ui.W * 0.27, y = ui.H / 2, text = "در حال دریافت...",
		font = theme.font.sm, color = theme.color.text_dim })
	rastar_service.friends(function(ok, data)
		if not active then return end
		if loadingF then gui.delete_node(loadingF); loadingF = nil end
		local list = common.aslist(data)
		if not ok or #list == 0 then
			ui.text({ parent = g, x = ui.W * 0.27, y = ui.H / 2, text = "دوستی نداری", font = theme.font.sm, color = theme.color.text_dim })
			return
		end
		local y = ui.H - 150
		for i, f in ipairs(list) do
			if i > 5 then break end
			local name = f.name or f.firstName or f.username or ("دوست " .. i)
			local card = ui.box({ parent = g, x = ui.W * 0.27, y = y, w = ui.W * 0.4, h = 56,
				color = theme.color.panel, texture = theme.img.card, slice = theme.slice.card })
			ui.pop_in(card, 0.26, 0.04 * i)
			ui.text({ parent = card, x = 0, y = 0, text = name, font = theme.font.sm, color = theme.color.text })
			y = y - 64
		end
	end)

	-- clans
	local loadingC = ui.text({ parent = g, x = ui.W * 0.73, y = ui.H / 2, text = "در حال دریافت...",
		font = theme.font.sm, color = theme.color.text_dim })
	rastar_service.clans(function(ok, data)
		if not active then return end
		if loadingC then gui.delete_node(loadingC); loadingC = nil end
		local list = common.aslist(data)
		if not ok or #list == 0 then
			ui.text({ parent = g, x = ui.W * 0.73, y = ui.H / 2, text = "کلنی نیست", font = theme.font.sm, color = theme.color.text_dim })
			return
		end
		local y = ui.H - 150
		for i, c in ipairs(list) do
			if i > 5 then break end
			local id = c.id or c._id
			local name = c.name or c.title or ("کلن " .. i)
			local card = ui.box({ parent = g, x = ui.W * 0.73, y = y, w = ui.W * 0.4, h = 56,
				color = theme.color.panel, texture = theme.img.card, slice = theme.slice.card })
			ui.pop_in(card, 0.26, 0.04 * i)
			ui.text({ parent = card, x = (ui.W * 0.4) / 2 - 16, y = 0, text = name, font = theme.font.sm,
				color = theme.color.text, pivot = gui.PIVOT_E })
			ui.button({ parent = card, x = -(ui.W * 0.4) / 2 + 50, y = 0, w = 80, h = 40, text = "عضویت",
				font = theme.font.sm, color = theme.color.accent2, on_click = function()
					rastar_service.join_clan(id, function(ok2)
						ui.toast(ok2 and "به کلن پیوستی!" or "عضویت ناموفق", ok2 and "success" or "error")
					end)
				end })
			y = y - 64
		end
	end)
end

function M.leave()
	active = false
	if L then L.clear() end
end

return M
