-- Protocol constants shared with the Colyseus server (server/src/protocol.ts).
-- Keep both files in sync.
local M = {}

M.PHASE = {
	WAITING    = "WAITING_FOR_PLAYERS",
	SHOW       = "SHOW_QUESTION",
	ANSWER     = "ANSWER_PHASE",
	RESOLUTION = "RESOLUTION_PHASE",
	GAME_OVER  = "GAME_OVER",
}

M.SKILL = {
	FIFTYFIFTY = "fiftyfifty",
	FREEZE     = "freeze",
	SHIELD     = "shield",
	DOUBLE     = "double",
}

-- ordered list + presentation metadata for the skill bar.
-- glyph uses only characters present in persian.ttf (no emoji).
-- color is a key into theme.color.
M.SKILL_LIST = {
	{ id = "fiftyfifty", label = "۵۰:۵۰",  glyph = "۵۰", color = "accent2", desc = "حذف دو گزینه غلط" },
	{ id = "freeze",     label = "انجماد", glyph = "یخ", color = "accent",  desc = "کند کردن حریف" },
	{ id = "shield",     label = "سپر",    glyph = "سپر", color = "warning", desc = "دفع آسیب بعدی" },
	{ id = "double",     label = "دوبل",   glyph = "۲",  color = "gold",    desc = "دو برابر امتیاز بعدی" },
}

return M
