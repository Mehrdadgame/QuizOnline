-- Leaderboard. Pulls the top scores + my rank from Rastar.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local common         = require "screens.common"
local rastar_service = require "modules.rastar_service"

local M = {}
local L, active

function M.enter(g, params)
	L = common.listeners()
	active = true
	common.header(g, "لیدربورد")
	local loading = common.loading(g, "در حال دریافت رتبه‌ها...")

	rastar_service.leaderboard_top(1, 7, function(ok, items)
		if not active then return end
		if loading then gui.delete_node(loading); loading = nil end
		if not ok or type(items) ~= "table" or #items == 0 then
			common.empty(g, ok and "هنوز رکوردی ثبت نشده" or "اتصال به سرور برقرار نشد")
			return
		end
		local y = ui.H - 120
		for i, it in ipairs(items) do
			if i > 7 then break end
			local u = it.user or {}
			local name = u.name or u.firstName or u.username or "بازیکن"
			local rc = (i == 1 and theme.color.gold) or (i == 2 and theme.color.text_dim)
				or (i == 3 and theme.color.warning) or theme.color.accent
			common.row({ parent = g, y = y, rank = it.rank or i, rank_color = rc, title = name,
				right = ui.fa_num(it.score or 0), delay = 0.04 * i })
			y = y - 66
		end
	end)

	rastar_service.my_rank(function(ok, mine)
		if not active then return end
		if ok and type(mine) == "table" then
			local r = mine.rank or (mine.user and mine.user.rank)
			local v = mine.value or mine.score
			if r then
				common.row({ parent = g, y = 56, rank = r, rank_color = theme.color.success,
					title = "رتبه تو", right = ui.fa_num(v or 0), color = theme.color.panel_light })
			end
		end
	end)
end

function M.leave()
	active = false
	if L then L.clear() end
end

return M
