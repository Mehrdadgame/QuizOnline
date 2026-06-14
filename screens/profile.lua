-- Profile. Identity, wallet, energy and last-match info from Rastar; lets the
-- player change their display name.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local screen         = require "modules.screen"
local common         = require "screens.common"
local device         = require "modules.device"
local rastar_service = require "modules.rastar_service"

local M = {}
local L, active

local function info_row(g, y, label, value)
	local row = common.panel({ parent = g, x = ui.W / 2, y = y, w = ui.W - 120, h = 56, color = theme.color.panel })
	ui.text({ parent = row, x = (ui.W - 120) / 2 - 20, y = 0, text = label, font = theme.font.sm,
		color = theme.color.text_dim, pivot = gui.PIVOT_E })
	local val = ui.text({ parent = row, x = -(ui.W - 120) / 2 + 20, y = 0, text = value or "—",
		font = theme.font.md, color = theme.color.text, pivot = gui.PIVOT_W })
	return val
end

function M.enter(g, params)
	L = common.listeners()
	active = true
	common.header(g, "پروفایل")

	local nm = rastar_service.account.name or "بازیکن"
	local av = ui.box({ parent = g, x = ui.W / 2, y = ui.H - 130, w = 110, h = 110, color = theme.color.accent, texture = theme.img.circle })
	ui.pop_in(av, 0.4)
	ui.text({ parent = av, x = 0, y = 0, text = "★", font = theme.font.xl, color = theme.color.on_accent })
	ui.text({ parent = g, x = ui.W / 2, y = ui.H - 205, text = nm, font = theme.font.lg, color = theme.color.text })

	local y = ui.H - 270
	local coins_val = info_row(g, y, "سکه", ui.fa_num(rastar_service.currency.value or 0)); y = y - 66
	local energy_val = info_row(g, y, "انرژی", rastar_service.energy.value and ui.fa_num(rastar_service.energy.value) or "—"); y = y - 66
	local last_val = info_row(g, y, "آخرین بازی", "—"); y = y - 66
	local did = device.load().device_id or "—"
	info_row(g, y, "شناسه دستگاه", did:sub(1, 14) .. "…"); y = y - 66

	ui.button({ parent = g, x = ui.W / 2, y = 80, w = 260, h = 60, text = "تغییر نام",
		font = theme.font.md, color = theme.color.panel_light, text_color = theme.color.text,
		on_click = function() screen.show("login") end })

	L.on("rastar:currency", function() if active then ui.set_text(coins_val, ui.fa_num(rastar_service.currency.value or 0)) end end)
	L.on("rastar:energy", function() if active then ui.set_text(energy_val, rastar_service.energy.value and ui.fa_num(rastar_service.energy.value) or "—") end end)

	rastar_service.load_data("last_match", function(ok, data)
		if not active then return end
		local v = data and (data.value or data)
		if type(v) == "table" and v.score then
			local res = v.outcome == "win" and "برد" or v.outcome == "lose" and "باخت" or "مساوی"
			ui.set_text(last_val, res .. " · " .. ui.fa_num(v.score))
		end
	end)
end

function M.leave()
	active = false
	if L then L.clear() end
end

return M
