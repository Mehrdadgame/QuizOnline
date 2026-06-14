-- Tiny synchronous pub/sub bus so screens stay decoupled from the network
-- and Rastar layers.
local M = {}

local subs = {}

function M.on(name, fn)
	subs[name] = subs[name] or {}
	table.insert(subs[name], fn)
	return fn
end

function M.off(name, fn)
	local list = subs[name]
	if not list then return end
	for i = #list, 1, -1 do
		if list[i] == fn then table.remove(list, i) end
	end
end

function M.clear(name)
	if name then subs[name] = nil else subs = {} end
end

function M.emit(name, ...)
	local list = subs[name]
	if not list then return end
	-- iterate a copy so handlers may unsubscribe during dispatch
	local snapshot = {}
	for i = 1, #list do snapshot[i] = list[i] end
	for i = 1, #snapshot do
		local ok, err = pcall(snapshot[i], ...)
		if not ok then print("[events] handler error for '" .. tostring(name) .. "': " .. tostring(err)) end
	end
end

return M
