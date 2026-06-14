-- Shop. Lists buyable avatars from Rastar; falls back to demo cosmetic packs
-- that spend the coin currency so the economy loop is always demonstrable.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local common         = require "screens.common"
local rastar_service = require "modules.rastar_service"

local M = {}
local L, active, coin_chip

local PLACEHOLDERS = {
	{ name = "آواتار طلایی", price = 100, color = "gold" },
	{ name = "قاب الماسی", price = 250, color = "accent2" },
	{ name = "نشان قهرمان", price = 500, color = "violet" },
}

local function refresh_coins()
	if coin_chip then ui.set_text(coin_chip.label, ui.fa_num(rastar_service.currency.value or 0)) end
end

local function add_row(g, y, name, price, color, on_buy, delay)
	local row = common.row({ parent = g, y = y, title = name, sub = ui.fa_num(price) .. " سکه",
		color = theme.color.panel, delay = delay })
	ui.box({ parent = row, x = (ui.W - 80) / 2 - 36, y = 0, w = 40, h = 40, color = color, texture = theme.img.circle })
	ui.button({ parent = row, x = -(ui.W - 80) / 2 + 70, y = 0, w = 110, h = 46, text = "خرید",
		font = theme.font.sm, color = theme.color.success, on_click = on_buy })
end

function M.enter(g, params)
	L = common.listeners()
	active = true
	common.header(g, "فروشگاه")
	coin_chip = common.chip({ parent = g, x = ui.W - 90, y = ui.H - 44, w = 140, dot = theme.color.gold,
		text = ui.fa_num(rastar_service.currency.value or 0) })
	L.on("rastar:currency", refresh_coins)

	local loading = common.loading(g, "در حال دریافت اجناس...")

	rastar_service.avatars(function(ok, data)
		if not active then return end
		if loading then gui.delete_node(loading); loading = nil end
		local list = common.aslist(data)
		local y = ui.H - 120

		if ok and type(list) == "table" and #list > 0 then
			for i, it in ipairs(list) do
				if i > 6 then break end
				local id = it.id or it._id
				local name = it.name or it.title or ("آواتار " .. i)
				local price = it.price or it.cost or it.coin or 0
				add_row(g, y, name, price, theme.color.accent, function()
					rastar_service.buy_avatar(id, function(ok2)
						if ok2 then ui.toast("خریداری شد!", "success"); rastar_service.refresh_currency()
						else ui.toast("خرید ناموفق", "error") end
					end)
				end, 0.04 * i)
				y = y - 70
			end
		else
			-- demo packs (spend coins directly)
			for i, p in ipairs(PLACEHOLDERS) do
				add_row(g, y, p.name, p.price, theme.color[p.color], function()
					rastar_service.spend_coins(p.price, function(ok2)
						if ok2 then ui.toast("خریداری شد!", "success")
						else ui.toast("سکه کافی نیست", "warn") end
					end)
				end, 0.04 * i)
				y = y - 70
			end
		end
	end)
end

function M.leave()
	active = false
	if L then L.clear() end
end

return M
