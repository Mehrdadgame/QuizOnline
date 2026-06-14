-- Visual theme: palette, font names (must match the entries declared in
-- /main/ui.gui), and common sizing. Colors are vmath.vector4 in 0..1 RGBA.
local M = {}

local function hex(s, a)
	-- "#rrggbb" or "rrggbb" -> vector4
	s = s:gsub("#", "")
	local r = tonumber(s:sub(1, 2), 16) / 255
	local g = tonumber(s:sub(3, 4), 16) / 255
	local b = tonumber(s:sub(5, 6), 16) / 255
	return vmath.vector4(r, g, b, a or 1)
end
M.hex = hex

M.color = {
	bg          = hex("0d1030"),
	bg2         = hex("171c4a"),
	panel       = hex("232a5e"),
	panel_light = hex("2f3a7d"),
	panel_dark  = hex("1a1f47"),

	accent      = hex("5b6cff"),
	accent2     = hex("00d2c6"),
	violet      = hex("9b6bff"),

	success     = hex("2ecc71"),
	danger      = hex("ff5a6e"),
	warning     = hex("ffb020"),
	gold        = hex("ffd23f"),

	text        = hex("f2f4ff"),
	text_dim    = hex("9aa3d8"),
	on_accent   = hex("ffffff"),

	hp          = hex("ff5a6e"),
	hp_track    = hex("3a2440"),
	charge      = hex("00d2c6"),
	charge_track= hex("203a55"),

	option      = hex("2a336e"),
	option_hi   = hex("3a458f"),
	shadow      = hex("000010", 0.35),
	overlay     = hex("05071c", 0.78),
}

-- font names — declared in /main/ui.gui, built from /rastar/fonts/persian.ttf
M.font = {
	xl = "ui_xl",
	lg = "ui_lg",
	md = "ui_md",
	sm = "ui_sm",
}

-- atlas image names — declared in /assets/ui.atlas
M.img = {
	card   = "card",
	circle = "circle",
	ring   = "ring",
	pixel  = "pixel",
	glow   = "glow",
}

M.slice = {
	card   = vmath.vector4(28, 28, 28, 28),
	circle = vmath.vector4(31, 31, 31, 31),
	ring   = vmath.vector4(31, 31, 31, 31),
}

return M
