-- Tasks / rewards. Daily streak trigger, a chance-game spin, and the task list
-- with claim buttons — exercising the streaks, chance-game and tasks modules.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local common         = require "screens.common"
local rastar_service = require "modules.rastar_service"

local M = {}
local L, active

function M.enter(g, params)
	L = common.listeners()
	active = true
	common.header(g, "ماموریت‌ها و جوایز")

	-- daily reward + chance game
	ui.button({ parent = g, x = ui.W / 2 - 150, y = ui.H - 130, w = 260, h = 80, text = "جایزه روزانه",
		font = theme.font.md, color = theme.color.gold, text_color = theme.color.bg, on_click = function()
			rastar_service.trigger_daily(function(ok)
				ui.toast(ok and "جایزه روزانه دریافت شد!" or "امروز قبلاً گرفتی", ok and "success" or "warn")
				if ok then rastar_service.refresh_currency() end
			end)
		end })

	ui.button({ parent = g, x = ui.W / 2 + 150, y = ui.H - 130, w = 260, h = 80, text = "گردونه شانس",
		font = theme.font.md, color = theme.color.violet, on_click = function()
			rastar_service.chance_games(function(ok, data)
				if not active then return end
				local list = common.aslist(data)
				if ok and list[1] then
					local id = list[1].id or list[1]._id
					rastar_service.play_chance(id, function(ok2, res)
						ui.toast(ok2 and "جایزه گردونه دریافت شد!" or "الان نمی‌توانی بچرخانی", ok2 and "success" or "warn")
						if ok2 then rastar_service.refresh_currency() end
					end)
				else
					ui.toast("گردونه‌ای فعال نیست", "warn")
				end
			end)
		end })

	-- task list
	local loading = common.loading(g, "در حال دریافت ماموریت‌ها...")
	rastar_service.tasks(function(ok, data)
		if not active then return end
		if loading then gui.delete_node(loading); loading = nil end
		local list = common.aslist(data)
		if not ok or #list == 0 then
			common.empty(g, ok and "ماموریت فعالی نیست" or "اتصال به سرور برقرار نشد")
			return
		end
		local y = ui.H - 230
		for i, t in ipairs(list) do
			if i > 5 then break end
			local id = t.id or t._id
			local title = t.title or t.name or ("ماموریت " .. i)
			local done = t.completed or t.isCompleted or t.claimed
			local row = common.row({ parent = g, y = y, title = title,
				sub = done and "تکمیل‌شده" or "در حال انجام", delay = 0.05 * i })
			ui.button({ parent = row, x = -(ui.W - 80) / 2 + 70, y = 0, w = 110, h = 46,
				text = "دریافت", font = theme.font.sm, color = theme.color.success, on_click = function()
					rastar_service.claim_task(id, function(ok2)
						ui.toast(ok2 and "جایزه گرفته شد!" or "هنوز قابل دریافت نیست", ok2 and "success" or "warn")
						if ok2 then rastar_service.refresh_currency() end
					end)
				end })
			y = y - 70
		end
	end)
end

function M.leave()
	active = false
	if L then L.clear() end
end

return M
