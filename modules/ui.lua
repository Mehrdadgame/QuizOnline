-- Procedural GUI builder + animation helpers. All functions operate on the
-- CURRENT gui scene, so they must be called from within a gui_script context
-- (ui.gui_script or a screen module invoked by it).
--
-- Philosophy: keep the .gui files almost empty (just font/texture declarations)
-- and build every node here in Lua. This makes layout data-driven and makes the
-- "simple UI, smooth animation" goal trivial — everything animates via gui.animate.
local theme = require "modules.theme"
local farsi = require "rastar.farsi"

local M = {
	W = 960,
	H = 640,
	buttons = {}, -- active clickable registry (reset per screen)
	ATLAS = "ui",
}

function M.init()
	M.W = sys.get_config_int("display.width", 960)
	M.H = sys.get_config_int("display.height", 640)
end

-- ───────────────────────────── text shaping ─────────────────────────────
function M.shape(s)
	s = tostring(s)
	if farsi.has_rtl(s) then return farsi.display(s) end
	return s
end

-- Western digits -> Persian digits (persian.ttf ships ۰-۹).
local FA_DIGITS = { ["0"] = "۰", ["1"] = "۱", ["2"] = "۲", ["3"] = "۳", ["4"] = "۴",
	["5"] = "۵", ["6"] = "۶", ["7"] = "۷", ["8"] = "۸", ["9"] = "۹" }
function M.fa_num(n)
	return (tostring(n):gsub("%d", FA_DIGITS))
end

-- ───────────────────────────── node builders ────────────────────────────
local function apply_common(n, o)
	if o.parent then gui.set_parent(n, o.parent, false) end
	gui.set_pivot(n, o.pivot or gui.PIVOT_CENTER)
	if o.adjust then gui.set_adjust_mode(n, o.adjust) end
	if o.layer then gui.set_layer(n, o.layer) end
	if o.id then M._ids = M._ids or {}; M._ids[o.id] = n end
end

-- A box node. opts: parent,x,y,w,h,color,texture(img name),slice,alpha,pivot,id,enabled
function M.box(o)
	o = o or {}
	local n = gui.new_box_node(vmath.vector3(o.x or 0, o.y or 0, 0), vmath.vector3(o.w or 100, o.h or 100, 0))
	apply_common(n, o)
	if o.texture then
		gui.set_texture(n, M.ATLAS)
		gui.play_flipbook(n, o.texture)
		if o.slice then gui.set_slice9(n, o.slice) end
	else
		-- a flat colored quad still needs a texture in GUI; use the 1px pixel
		gui.set_texture(n, M.ATLAS)
		gui.play_flipbook(n, theme.img.pixel)
	end
	local c = o.color and vmath.vector4(o.color.x, o.color.y, o.color.z, o.color.w) or vmath.vector4(1, 1, 1, 1)
	if o.alpha then c.w = o.alpha end
	gui.set_color(n, c)
	if o.enabled ~= nil then gui.set_enabled(n, o.enabled) end
	return n
end

-- A non-drawing group node anchored at the origin (0,0). Children use absolute
-- screen coordinates. Animating the group's color.w fades the whole subtree
-- (GUI alpha is inherited), and moving it slides the subtree — ideal for screen
-- transitions. Zero size means the group itself paints nothing.
function M.group(o)
	o = o or {}
	local n = gui.new_box_node(vmath.vector3(0, 0, 0), vmath.vector3(0, 0, 0))
	if o.parent then gui.set_parent(n, o.parent, false) end
	gui.set_pivot(n, gui.PIVOT_CENTER)
	if o.layer then gui.set_layer(n, o.layer) end
	return n
end

-- A text node. opts: parent,x,y,text,font,color,pivot,width,scale,id,line_break
function M.text(o)
	o = o or {}
	local n = gui.new_text_node(vmath.vector3(o.x or 0, o.y or 0, 0), M.shape(o.text or ""))
	apply_common(n, o)
	gui.set_font(n, o.font or theme.font.md)
	gui.set_color(n, o.color or theme.color.text)
	if o.width then
		gui.set_size(n, vmath.vector3(o.width, o.h or 200, 0))
		gui.set_line_break(n, o.line_break ~= false)
	end
	if o.scale then gui.set_scale(n, vmath.vector3(o.scale, o.scale, 1)) end
	return n
end

-- update a text node's string (re-shapes Persian)
function M.set_text(node, s)
	gui.set_text(node, M.shape(s))
end

-- A clickable button (card + centered label). Returns a btn table.
function M.button(o)
	o = o or {}
	local color = o.color or theme.color.accent
	local root = M.box({
		parent = o.parent, x = o.x, y = o.y, w = o.w or 220, h = o.h or 64,
		color = color, texture = o.texture or theme.img.card, slice = o.slice or theme.slice.card,
		pivot = o.pivot,
	})
	local label
	if o.text then
		label = M.text({ parent = root, x = 0, y = 0, text = o.text, font = o.font or theme.font.md,
			color = o.text_color or theme.color.on_accent })
	end
	if o.icon then
		M.text({ parent = root, x = (o.w or 220) / 2 - 30, y = 0, text = o.icon, font = o.font or theme.font.md,
			color = o.text_color or theme.color.on_accent })
	end
	local btn = { root = root, label = label, fn = o.on_click, enabled = o.enabled ~= false,
		base_color = vmath.vector4(color.x, color.y, color.z, color.w), id = o.id }
	if o.id then M._ids = M._ids or {}; M._ids[o.id] = btn end
	table.insert(M.buttons, btn)
	return btn
end

function M.set_enabled(btn, on)
	btn.enabled = on
	local c = vmath.vector4(btn.base_color.x, btn.base_color.y, btn.base_color.z, on and 1 or 0.45)
	gui.set_color(btn.root, c)
end

-- ───────────────────────────── progress bars ────────────────────────────
-- Returns { set = function(fraction, animated) } for an HP/charge style bar.
function M.bar(o)
	o = o or {}
	local w, h = o.w or 200, o.h or 14
	local track = M.box({ parent = o.parent, x = o.x, y = o.y, w = w, h = h,
		color = o.track or theme.color.hp_track, texture = theme.img.card, slice = theme.slice.card, pivot = o.pivot })
	local fillw = w - 4
	local fill = M.box({ parent = track, x = -fillw / 2, y = 0, w = fillw, h = h - 4,
		color = o.fill or theme.color.hp, texture = theme.img.card, slice = theme.slice.card, pivot = gui.PIVOT_W })
	local api = { track = track, fill = fill, w = fillw }
	function api.set(frac, animated)
		frac = math.max(0, math.min(1, frac or 0))
		local target = vmath.vector3(math.max(0.001, fillw * frac), h - 4, 0)
		if animated then
			gui.animate(fill, gui.PROP_SIZE, target, gui.EASING_OUTCUBIC, 0.35)
		else
			gui.set_size(fill, target)
		end
	end
	return api
end

-- ───────────────────────────── animations ───────────────────────────────
function M.fade(node, to, dur, delay, cb)
	gui.animate(node, "color.w", to, gui.EASING_OUTQUAD, dur or 0.25, delay or 0, cb)
end

function M.scale(node, to, dur, delay, cb, easing)
	local v = type(to) == "number" and vmath.vector3(to, to, 1) or to
	gui.animate(node, gui.PROP_SCALE, v, easing or gui.EASING_OUTBACK, dur or 0.3, delay or 0, cb)
end

function M.move(node, to, dur, delay, cb, easing)
	gui.animate(node, gui.PROP_POSITION, to, easing or gui.EASING_OUTCUBIC, dur or 0.35, delay or 0, cb)
end

function M.color(node, to, dur, delay, cb)
	gui.animate(node, gui.PROP_COLOR, to, gui.EASING_OUTQUAD, dur or 0.25, delay or 0, cb)
end

-- pop in: scale 0.6 -> 1 with overshoot + fade
function M.pop_in(node, dur, delay)
	gui.set_scale(node, vmath.vector3(0.6, 0.6, 1))
	local c = gui.get_color(node); local a = c.w; c.w = 0; gui.set_color(node, c)
	M.fade(node, a, (dur or 0.3) * 0.8, delay)
	M.scale(node, 1, dur or 0.34, delay)
end

-- slide + fade in from an offset (dx,dy)
function M.slide_in(node, dx, dy, dur, delay)
	local p = gui.get_position(node)
	gui.set_position(node, vmath.vector3(p.x + (dx or 0), p.y + (dy or 0), p.z))
	local c = gui.get_color(node); local a = c.w; c.w = 0; gui.set_color(node, c)
	M.fade(node, a, dur or 0.3, delay)
	M.move(node, p, dur or 0.4, delay)
end

-- looping gentle pulse (e.g. for "your turn" highlights)
function M.pulse(node, amp, dur)
	amp = amp or 0.06
	gui.animate(node, gui.PROP_SCALE, vmath.vector3(1 + amp, 1 + amp, 1), gui.EASING_INOUTSINE,
		dur or 0.7, 0, nil, gui.PLAYBACK_LOOP_PINGPONG)
end

function M.stop(node, prop)
	gui.cancel_animation(node, prop or gui.PROP_SCALE)
end

-- quick shake on the X axis (wrong answer / damage)
function M.shake(node, intensity, dur)
	intensity = intensity or 10
	local p = gui.get_position(node)
	local seq = { intensity, -intensity, intensity * 0.6, -intensity * 0.6, intensity * 0.3, 0 }
	local step = (dur or 0.4) / #seq
	local i = 0
	local function next_step()
		i = i + 1
		if i > #seq then gui.set_position(node, p); return end
		gui.animate(node, "position.x", p.x + seq[i], gui.EASING_OUTQUAD, step, 0, next_step)
	end
	next_step()
end

-- a rising, fading floating label (damage numbers / "+120")
function M.float_text(parent, str, x, y, color, font)
	local n = M.text({ parent = parent, x = x, y = y, text = str, font = font or theme.font.lg, color = color or theme.color.gold })
	M.scale(n, 1.15, 0.18, 0, function() M.scale(n, 1.0, 0.15) end)
	gui.animate(n, gui.PROP_POSITION, vmath.vector3(x, y + 70, 0), gui.EASING_OUTQUAD, 0.9)
	M.fade(n, 0, 0.5, 0.45, function() gui.delete_node(n) end)
	return n
end

-- ───────────────────────────── toast ────────────────────────────────────
function M.toast(text, kind)
	local color = theme.color.panel_light
	if kind == "error" then color = theme.color.danger
	elseif kind == "success" then color = theme.color.success
	elseif kind == "warn" then color = theme.color.warning end
	local root = M.box({ x = M.W / 2, y = M.H - 60, w = 460, h = 56, color = color,
		texture = theme.img.card, slice = theme.slice.card })
	gui.set_layer(root, "overlay")
	M.text({ parent = root, x = 0, y = 0, text = text, font = theme.font.md, color = theme.color.on_accent })
	gui.set_position(root, vmath.vector3(M.W / 2, M.H + 40, 0))
	M.move(root, vmath.vector3(M.W / 2, M.H - 60, 0), 0.4)
	M.move(root, vmath.vector3(M.W / 2, M.H + 40, 0), 0.4, 2.0, function() gui.delete_node(root) end)
end

-- ───────────────────────────── input routing ────────────────────────────
function M.reset_buttons()
	M.buttons = {}
end

local TOUCH = hash("touch")

local function press_visual(btn, down)
	gui.cancel_animation(btn.root, gui.PROP_SCALE)
	M.scale(btn.root, down and 0.94 or 1.0, down and 0.08 or 0.18, 0, nil,
		down and gui.EASING_OUTQUAD or gui.EASING_OUTBACK)
end

-- Call from gui_script.on_input. Returns true if a button consumed the touch.
function M.on_input(action_id, action)
	if action_id ~= TOUCH then return false end
	if action.pressed then
		for i = #M.buttons, 1, -1 do
			local b = M.buttons[i]
			if b.enabled and gui.pick_node(b.root, action.x, action.y) then
				b._down = true
				press_visual(b, true)
				return true
			end
		end
	elseif action.released then
		for i = #M.buttons, 1, -1 do
			local b = M.buttons[i]
			if b._down then
				b._down = false
				press_visual(b, false)
				if b.enabled and gui.pick_node(b.root, action.x, action.y) and b.fn then
					b.fn(b)
				end
				return true
			end
		end
	end
	return false
end

return M
