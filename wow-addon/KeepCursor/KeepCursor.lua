-- KeepCursor (WoW side). All rights reserved. Copyright (c) 2026 Bates LLC / Daniel Bates.
--
-- On macOS, if WoW leaves camera mode while it is in the background, the OS
-- keeps the pointer captured: the gauntlet disappears and the pointer will not
-- move, while WoW thinks it is not in mouselook. Starting mouselook and stopping
-- it on the next frame releases the capture (the reset CombatMode ships, PR #179).
--
-- That reset turns the character to face the camera, so only the player sends it
-- (/kc or a key). A detected freeze prints a hint and does nothing else.

KeepCursorDB = KeepCursorDB or {}
local db

BINDING_HEADER_KEEPCURSOR = "KeepCursor"
BINDING_NAME_KEEPCURSOR_UNLOCK = "Unlock frozen mouse pointer"
local PREFIX = "|cffffd11aKeepCursor:|r "
local SETTLE = 0.15                 -- after release, let the client restore the pointer
local STALL_SECONDS = 0.4           -- frozen pointer with real movement before acting
local STALL_SECONDS_MOUSELOOK = 1.0 -- stuck mouselook with no button held
local STALL_FRAMES = 12             -- one long hitch frame can never satisfy the wait
local STALL_DISTANCE = 20           -- accumulated GetCursorDelta movement
local GAP_RESET = 0.2               -- a pause in movement restarts the count
local HINT_COOLDOWN = 30
local VERIFY_WINDOW = 2

local armed, armAt, ax, ay, wasHeld = false, 0, 0, 0, false
local stallTime, stallDist, stallFrames, stallMode, lastMotion = 0, 0, 0, nil, -math.huge
local lastHint = -math.huge
local loading = false
local verifyUntil, verifySource, verifyX, verifyY

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg) end

local function Log(event)
	db.log = db.log or {}
	table.insert(db.log, date("%Y-%m-%d %H:%M:%S") .. " " .. event)
	while #db.log > 30 do table.remove(db.log, 1) end
end

local function AnyButtonDown()
	return IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
		or IsMouseButtonDown("MiddleButton") or IsMouseButtonDown("Button4")
		or IsMouseButtonDown("Button5")
end

local function KeyHeld(binding)
	if not binding or not IsKeyDown then return false end
	return IsKeyDown(binding:match("^.*%-(.+)$") or binding) and true or false
end

local function SteerKeyDown()
	local k1, k2 = GetBindingKey("MOVEANDSTEER")
	return KeyHeld(k1) or KeyHeld(k2)
end

local function Busy()
	return loading or (SpellIsTargeting and SpellIsTargeting()) or (GetCursorInfo and GetCursorInfo() ~= nil)
		or (CinematicFrame and CinematicFrame:IsShown()) or (MovieFrame and MovieFrame:IsShown())
end

local function AtScreenEdge(x, y)
	local scale = UIParent:GetEffectiveScale()
	local w, h = GetScreenWidth() * scale, GetScreenHeight() * scale
	return x <= 2 or y <= 2 or x >= w - 2 or y >= h - 2
end

local function ResetStall(mode)
	stallTime, stallDist, stallFrames, stallMode = 0, 0, 0, mode
end

function KeepCursor_Unlock(source)
	if not db then return end
	source = source or "manual"
	MouselookStart()
	C_Timer.After(0, function() MouselookStop() end)
	db.stats[source] = (db.stats[source] or 0) + 1
	verifyUntil, verifySource = GetTime() + VERIFY_WINDOW, source
	verifyX, verifyY = GetCursorPosition()
	Log(source .. " unlock")
	Print("pointer reset sent.")
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("LOADING_SCREEN_ENABLED")
frame:RegisterEvent("LOADING_SCREEN_DISABLED")
frame:SetScript("OnEvent", function(self, event, name)
	if event == "LOADING_SCREEN_ENABLED" then loading = true; armed = false; return end
	if event == "LOADING_SCREEN_DISABLED" then loading = false; armed = false; return end
	if name ~= "KeepCursor" then return end
	self:UnregisterEvent("ADDON_LOADED")
	db = KeepCursorDB
	db.stats = db.stats or {}
	db.auto = nil
	if not db.welcomed then
		db.welcomed = true
		Print("loaded. If the gauntlet vanishes and the mouse is frozen, type /kc (or bind a key: Key Bindings > AddOns > KeepCursor).")
	end
end)

frame:SetScript("OnUpdate", function(_, elapsed)
	if not db then return end
	local now = GetTime()
	local x, y = GetCursorPosition()

	if verifyUntil then
		if math.abs(x - verifyX) > 1 or math.abs(y - verifyY) > 1 then
			db.stats[verifySource .. "_freed"] = (db.stats[verifySource .. "_freed"] or 0) + 1
			Log(verifySource .. " unlock: pointer moving again")
			verifyUntil = nil
		elseif now > verifyUntil then
			Log(verifySource .. " unlock: pointer did not move within " .. VERIFY_WINDOW .. "s")
			verifyUntil = nil
		end
	end

	-- Arm only when a camera turn / button hold ends; disarm once the pointer moves.
	local looking = IsMouselooking()
	local buttons = AnyButtonDown()
	local held = looking or buttons
	if held then
		armed = false
	elseif wasHeld then
		armed, armAt, ax, ay = true, now, x, y
	end
	wasHeld = held
	if armed then
		if now - armAt < SETTLE then
			ax, ay = x, y
		elseif math.abs(x - ax) > 1 or math.abs(y - ay) > 1 then
			armed = false
		end
	end

	-- Mode "a": pointer captured though WoW is not in mouselook.
	-- Mode "b": WoW stuck in mouselook with no mouse button or steer key held.
	local mode
	if not Busy() then
		if looking then
			if not buttons and not SteerKeyDown() then mode = "b" end
		elseif armed and now - armAt >= SETTLE and not AtScreenEdge(x, y) then
			mode = "a"
		end
	end
	if mode ~= stallMode then ResetStall(mode) end
	if not mode or not GetCursorDelta then return end

	local dx, dy = GetCursorDelta()
	local delta = math.abs(dx or 0) + math.abs(dy or 0)
	if now - lastMotion > GAP_RESET then ResetStall(mode) end
	if delta == 0 then return end
	lastMotion = now
	stallTime = stallTime + math.min(elapsed, 1 / 30)
	stallFrames = stallFrames + 1
	stallDist = stallDist + delta
	local needed = mode == "b" and STALL_SECONDS_MOUSELOOK or STALL_SECONDS
	if stallTime < needed or stallFrames < STALL_FRAMES or stallDist < STALL_DISTANCE then return end
	ResetStall(mode)

	if now - lastHint >= HINT_COOLDOWN then
		lastHint = now
		db.stats.detected = (db.stats.detected or 0) + 1
		Log("detected frozen pointer (mode " .. mode .. "), hint shown")
		Print("your mouse looks frozen. Type /kc (or press your KeepCursor key) to unlock it; your character will turn to face the camera.")
	end
end)

SLASH_KEEPCURSOR1 = "/kc"
SLASH_KEEPCURSOR2 = "/keepcursor"
SlashCmdList.KEEPCURSOR = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "stats" then
		local s = db.stats
		Print(string.format("detected %d | manual %d (freed %d) | key %d (freed %d)",
			s.detected or 0, s.manual or 0, s.manual_freed or 0, s.key or 0, s.key_freed or 0))
	else
		KeepCursor_Unlock("manual")
	end
end
