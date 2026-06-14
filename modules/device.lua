-- Persistent device id + small local profile (name/settings). The device id is
-- the account key for Rastar device-login, so it must be generated once and
-- stored. On HTML5 we use the browser CSPRNG (math.random has no entropy in the
-- browser and would collapse every player onto one account).
local M = {}

local SAVE = sys.get_save_file("quiz_online", "profile")

function M.load()
	local t = sys.load(SAVE)
	if type(t) ~= "table" then t = {} end
	return t
end

function M.save(t)
	sys.save(SAVE, t or {})
end

local function html5_uuid()
	if not html5 then return nil end
	local ok, v = pcall(html5.run,
		'(crypto.randomUUID ? crypto.randomUUID() : (Date.now()+"-"+Math.random())).replace(/[^a-z0-9]/gi,"")')
	if ok and type(v) == "string" and #v >= 16 then return "dfld-" .. v end
	return nil
end

local function fallback_uuid()
	local seed = os.time()
	if socket and socket.gettime then seed = seed + math.floor(socket.gettime() * 1000) end
	math.randomseed(seed)
	local hex = {}
	for i = 1, 32 do hex[i] = string.format("%x", math.random(0, 15)) end
	return "dfld-" .. table.concat(hex)
end

-- Returns device_id, profile (and persists if newly created).
function M.ensure_device_id(profile)
	profile = profile or M.load()
	if type(profile.device_id) == "string" and #profile.device_id >= 16 then
		return profile.device_id, profile
	end
	profile.device_id = html5_uuid() or fallback_uuid()
	M.save(profile)
	return profile.device_id, profile
end

return M
