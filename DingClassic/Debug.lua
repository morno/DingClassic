-- Debug.lua - debug event logger and log commands (active while Debug Mode is on).

local _, ns = ...
local DingClassic = ns.addon
local IsSecretValue = ns.IsSecretValue

-- Safely stringifies an event arg for logging: secret values (Midnight/Forever)
-- become "<secret>", since the secret string tostring() returns can't be
-- concatenated. Same behaviour as before the merge with IsSecretValue (tested
-- offline against mocked secret values, 2026-11-24).
local function SafeArgToString(v)
    if IsSecretValue(v) then return "<secret>" end
    local ok, result = pcall(tostring, v)
    return ok and result or "<unprintable>"
end

-- Debug helper: WoW Forever replaced Achievements with a "Legacy" system
-- (Legacy Challenges), and there's no public documentation yet for which
-- event/message fires when one is completed. This runs for as long as Debug
-- Mode is on and writes anything interesting into self.db.profile.eventLog
-- (real SavedVariables), so it can be read after the fact.

function DingClassic:StartEventSniffer()
    if not self.eventSniffer then
        self.eventSniffer = CreateFrame("Frame")
    end
    local sniffer = self.eventSniffer

    if not sniffer.RegisterAllEvents then
        self:Print("This client doesn't support RegisterAllEvents(), can't log events.")
        return
    end

    sniffer:RegisterAllEvents()
    sniffer:SetScript("OnEvent", function(_, event, ...)
        -- Silently record the first time we ever see each distinct event
        -- name (with its first set of args), so we catch entirely new
        -- triggers automatically instead of only ones matching our current
        -- keyword guesses. No chat spam - purely written to SavedVariables
        -- for later review via /dc showallevents.
        if not rawget(self.db.profile, "allEventsSeen") then
            self.db.profile.allEventsSeen = {}
        end
        if not self.db.profile.allEventsSeen[event] then
            local args = { ... }
            local parts = {}
            for i, v in ipairs(args) do parts[i] = SafeArgToString(v) end
            self.db.profile.allEventsSeen[event] = (#parts > 0) and table.concat(parts, ", ") or "(no args)"
        end

        local line
        if event == "CHAT_MSG_SYSTEM" then
            local msg = SafeArgToString((...))
            if msg:lower():match("legacy") or msg:lower():match("achievement") or msg:lower():match("challenge") then
                line = "[SYSTEM] " .. msg
            end
        elseif event:match("LEGACY") or event:match("CHALLENGE") or event:match("ACHIEVEMENT")
            or event:match("REWARD") or event:match("POINT") then
            local args = { ... }
            local parts = {}
            for i, v in ipairs(args) do parts[i] = SafeArgToString(v) end
            line = event .. " -> " .. table.concat(parts, ", ")
        end
        if line then
            self:LogDebugEvent(line)
        end
    end)
    self:Print("|cff00ff00[DingClassic]|r Event logging is on while Debug Mode is enabled. Complete a Legacy Challenge - it'll be captured even if you miss it in chat. Check with /dc showlog or /dc showallevents.")
end

function DingClassic:StopEventSniffer()
    if self.eventSniffer and self.eventSniffer.UnregisterAllEvents then
        self.eventSniffer:UnregisterAllEvents()
    end
end

-- Appends a timestamped line to the persistent debug log (real
-- SavedVariables - readable in .../SavedVariables/DingClassic.lua), capped
-- so it doesn't grow forever, and also echoes it to chat.
function DingClassic:ShowDebugLog()
    local log = self.db.profile.eventLog
    if not log or #log == 0 then
        self:Print("Debug event log is empty.")
    else
        self:Print("Debug event log (" .. #log .. " entries, showing last 20):")
        for i = math.max(1, #log - 19), #log do
            print("|cffff9900[Log]|r " .. log[i])
        end
    end
end

function DingClassic:ClearDebugLog()
    self.db.profile.eventLog = {}
    self:Print("Debug event log cleared.")
end

function DingClassic:ShowAllEvents(filter)
    local seen = self.db.profile.allEventsSeen or {}
    local names = {}
    for name in pairs(seen) do
        if not filter or name:lower():match(filter:lower()) then
            table.insert(names, name)
        end
    end
    table.sort(names)
    if #names == 0 then
        self:Print(filter and ("No captured events match '" .. filter .. "'.") or "No events captured yet - enable Debug Mode and play a bit first.")
    else
        self:Print(#names .. " distinct event(s)" .. (filter and (" matching '" .. filter .. "'") or "") .. ":")
        for _, name in ipairs(names) do
            print("|cff00ffff[Event]|r " .. name .. " -> " .. tostring(seen[name]))
        end
    end
end

function DingClassic:ClearAllEvents()
    self.db.profile.allEventsSeen = {}
    self:Print("Captured event-name list cleared.")
end

function DingClassic:LogDebugEvent(line)
    if not rawget(self.db.profile, "eventLog") then
        self.db.profile.eventLog = {}
    end
    local log = self.db.profile.eventLog
    table.insert(log, date("%H:%M:%S") .. "  " .. line)
    while #log > 200 do
        table.remove(log, 1)
    end
    print("|cffff9900[Sniff]|r " .. line)
end

-- Turns the debug event logger on/off to match Debug Mode, from any of the
-- places debugMode can be toggled (native panel, Ace3 panel, or on load if
-- it was already on in the saved profile).
function DingClassic:SetDebugMode(enabled)
    self.db.profile.debugMode = enabled
    if enabled then
        self:StartEventSniffer()
    else
        self:StopEventSniffer()
    end
end
