-- Match result. Shows the outcome, then runs the full Rastar reward pipeline:
-- grant coins, register the score on the leaderboard, report Win/Lose/Draw,
-- increment play count, bump the daily streak and store match history.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local screen         = require "modules.screen"
local common         = require "screens.common"
local net            = require "modules.net"
local rastar_service = require "modules.rastar_service"

local M = {}
local L

local REWARD = { win = 50, draw = 20, lose = 10 }

local function award(outcome, score)
	local coins = REWARD[outcome] or 0
	rastar_service.add_coins(coins, function(ok)
		if ok then ui.toast("+" .. ui.fa_num(coins) .. " سکه", "success") end
	end)
	rastar_service.submit_score(score or 0, { game = "quiz_online", outcome = outcome })
	rastar_service.report_result(outcome == "win" and "Win" or outcome == "lose" and "Lose" or "Draw")
	rastar_service.increment_play()
	rastar_service.trigger_daily()
	rastar_service.save_data("last_match", { score = score, outcome = outcome })
end

function M.enter(g, params)
	L = common.listeners()
	local snap = params and params.snapshot
	local mine = snap and snap.mine
	local opp = snap and snap.opp

	local outcome = "draw"
	if snap and snap.winnerId and snap.winnerId ~= "" then
		outcome = (snap.winnerId == snap.me) and "win" or "lose"
	end

	local title_txt, color
	if outcome == "win" then title_txt, color = "بردی!", theme.color.success
	elseif outcome == "lose" then title_txt, color = "باختی", theme.color.danger
	else title_txt, color = "مساوی", theme.color.warning end

	-- big banner
	local disc = ui.box({ parent = g, x = ui.W / 2, y = ui.H / 2 + 110, w = 150, h = 150, color = color, texture = theme.img.circle })
	ui.pop_in(disc, 0.5)
	ui.text({ parent = disc, x = 0, y = 0, text = outcome == "win" and "★" or (outcome == "lose" and "×" or "="),
		font = theme.font.xl, color = theme.color.on_accent, scale = 1.6 })
	local title = ui.text({ parent = g, x = ui.W / 2, y = ui.H / 2 + 10, text = title_txt, font = theme.font.xl, color = color })
	ui.pop_in(title, 0.5, 0.15)

	-- score panel
	local panel = common.panel({ parent = g, x = ui.W / 2, y = ui.H / 2 - 80, w = 420, h = 110, color = theme.color.panel })
	ui.text({ parent = panel, x = 110, y = 20, text = mine and (mine.name or "تو") or "تو", font = theme.font.sm, color = theme.color.text })
	ui.text({ parent = panel, x = 110, y = -18, text = ui.fa_num(mine and mine.score or 0), font = theme.font.lg, color = theme.color.gold })
	ui.text({ parent = panel, x = 0, y = 0, text = "—", font = theme.font.lg, color = theme.color.text_dim })
	ui.text({ parent = panel, x = -110, y = 20, text = opp and (opp.name or "حریف") or "حریف", font = theme.font.sm, color = theme.color.text })
	ui.text({ parent = panel, x = -110, y = -18, text = ui.fa_num(opp and opp.score or 0), font = theme.font.lg, color = theme.color.text })

	-- buttons
	ui.button({ parent = g, x = ui.W / 2 - 130, y = 90, w = 230, h = 64, text = "بازی دوباره", font = theme.font.md,
		color = theme.color.accent, on_click = function()
			net.disconnect(); screen.show("matchmaking", { mode = "online" })
		end })
	ui.button({ parent = g, x = ui.W / 2 + 130, y = 90, w = 230, h = 64, text = "خانه", font = theme.font.md,
		color = theme.color.panel_light, text_color = theme.color.text, on_click = function()
			net.disconnect(); screen.show("hub")
		end })

	-- run rewards once
	award(outcome, mine and mine.score or 0)
	-- the room will auto-dispose; drop our connection now
	timer.delay(0.5, false, function() net.disconnect() end)
end

function M.leave()
	if L then L.clear() end
end

return M
