-- Login / registration. Collects a display name (typed or random), then runs
-- a Rastar device-login and stores the name on the backend. The realtime game
-- does not require this to succeed, so a backend failure still proceeds.
local ui             = require "modules.ui"
local theme          = require "modules.theme"
local screen         = require "modules.screen"
local rastar_service = require "modules.rastar_service"

local M = {}
local name, field_text, cursor_on, blink, start_btn, busy

local RANDOM_NAMES = { "آرش", "سارا", "کیان", "نیلو", "رستم", "مانی", "پری", "بردیا", "ترانه", "هومن", "رها", "کاوه" }

local function utf8_trim_last(s)
	local i = #s
	while i > 0 and s:byte(i) >= 0x80 and s:byte(i) < 0xC0 do i = i - 1 end
	return s:sub(1, math.max(0, i - 1))
end

local function utf8_count(s)
	local _, n = s:gsub("[^\128-\191]", "")
	return n
end

local function refresh()
	ui.set_text(field_text, name == "" and "نام تو..." or name)
	gui.set_color(field_text, name == "" and theme.color.text_dim or theme.color.text)
	if start_btn then ui.set_enabled(start_btn, name ~= "" and not busy) end
end

function M.enter(g, params)
	name, cursor_on, blink, busy = "", true, 0, false

	ui.text({ parent = g, x = ui.W / 2, y = ui.H - 110, text = "خوش آمدی!", font = theme.font.xl, color = theme.color.text })
	ui.text({ parent = g, x = ui.W / 2, y = ui.H - 165, text = "یک نام برای خودت بگذار", font = theme.font.sm, color = theme.color.text_dim })

	local field = ui.box({ parent = g, x = ui.W / 2, y = ui.H / 2 + 30, w = 460, h = 76,
		color = theme.color.panel, texture = theme.img.card, slice = theme.slice.card })
	ui.pop_in(field, 0.3, 0.1)
	field_text = ui.text({ parent = field, x = 0, y = 0, text = "نام تو...", font = theme.font.lg, color = theme.color.text_dim })

	ui.button({ parent = g, x = ui.W / 2, y = ui.H / 2 - 60, w = 200, h = 50, text = "نام تصادفی",
		font = theme.font.sm, color = theme.color.panel_light, text_color = theme.color.text,
		on_click = function()
			name = RANDOM_NAMES[math.random(1, #RANDOM_NAMES)]
			refresh()
		end })

	start_btn = ui.button({ parent = g, x = ui.W / 2, y = ui.H / 2 - 145, w = 280, h = 68, text = "شروع بازی",
		font = theme.font.lg, color = theme.color.accent, on_click = M.submit })

	ui.text({ parent = g, x = ui.W / 2, y = 60, text = "می‌توانی تایپ کنی یا «نام تصادفی» را بزنی",
		font = theme.font.sm, color = theme.color.text_dim })

	refresh()
end

function M.submit()
	if busy or name == "" then return end
	busy = true
	refresh()
	ui.toast("در حال ورود...", "info")
	rastar_service.login(name, function(ok, data)
		if not ok then ui.toast("ورود آفلاین (بک‌اند در دسترس نیست)", "warn") end
		screen.show("hub")
	end)
end

function M.on_input(action_id, action)
	if action_id == hash("text") and action.text and not busy then
		if utf8_count(name) < 14 then
			name = name .. action.text
			refresh()
		end
		return true
	elseif action_id == hash("key_back") and (action.pressed or action.repeated) then
		name = utf8_trim_last(name)
		refresh()
		return true
	elseif action_id == hash("key_enter") and action.pressed then
		M.submit()
		return true
	end
	return false
end

function M.update(dt)
	blink = blink + dt
	if blink >= 0.5 then
		blink = 0
		cursor_on = not cursor_on
		if name ~= "" then ui.set_text(field_text, name .. (cursor_on and "│" or "")) end
	end
end

return M
