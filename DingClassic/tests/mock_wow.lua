-- Minimal mock of the WoW client API, just enough to load Ding Classic outside
-- the game and drive it with fake events. Loaded into a fresh environment per
-- scenario by run.lua. Not shipped with the addon (tests/ is excluded from
-- packages).
local M = {}

function M.install(env, opts)
    opts = opts or {}
    local log = { sends = {}, prints = {}, popups = {}, opened = {} }
    env.TEST = { log = log, frames = {}, aceEvents = {}, opts = opts }
    local T = env.TEST

    -- ---------- frames ----------
    local FrameMT = {}
    local function newFrame(kind, name, parent)
        local f = setmetatable({ _kind = kind, _scripts = {}, _hooks = {}, _events = {}, _shown = true,
            _parent = parent, _text = nil }, FrameMT)
        table.insert(T.frames, f)
        if name then env[name] = f end
        return f
    end
    local methods = {
        SetScript = function(self, k, fn) self._scripts[k] = fn end,
        GetScript = function(self, k) return self._scripts[k] end,
        HookScript = function(self, k, fn) self._hooks[k] = self._hooks[k] or {}; table.insert(self._hooks[k], fn) end,
        RegisterEvent = function(self, e) self._events[e] = true end,
        UnregisterEvent = function(self, e) self._events[e] = nil end,
        UnregisterAllEvents = function(self) self._events = {} end,
        RegisterAllEvents = function(self) self._allEvents = true end,
        Show = function(self) self._shown = true end,
        Hide = function(self) self._shown = false end,
        SetShown = function(self, v) self._shown = v and true or false end,
        IsShown = function(self) return self._shown end,
        IsVisible = function(self) return self._shown end,
        SetText = function(self, t) self._text = t end,
        GetText = function(self) return self._text end,
        CreateFontString = function(self) return newFrame("FontString", nil, self) end,
        CreateTexture = function(self) return newFrame("Texture", nil, self) end,
        GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
        GetWidth = function() return 100 end,
        GetHeight = function() return 20 end,
        GetValue = function(self) return self._value or 0 end,
        SetValue = function(self, v) self._value = v end,
        GetChecked = function(self) return self._checked end,
        SetChecked = function(self, v) self._checked = v end,
        GetNumber = function() return 0 end,
        GetParent = function(self) return self._parent end,
    }
    FrameMT.__index = function(_, k)
        if methods[k] then return methods[k] end
        return function() end -- any other widget method is a no-op
    end
    env.CreateFrame = function(kind, name, parent) return newFrame(kind, name, parent) end
    env.UIParent = newFrame("Frame", "UIParent")
    env.WorldFrame = newFrame("Frame", "WorldFrame")
    env.GameTooltip = newFrame("GameTooltip", "GameTooltip")
    env.GossipFrame = newFrame("Frame", "GossipFrame"); env.GossipFrame._shown = false
    env.QuestFrame = newFrame("Frame", "QuestFrame"); env.QuestFrame._shown = false

    -- Fire a game event to every frame registered for it (or for all events).
    function T.fire(event, ...)
        for _, f in ipairs(T.frames) do
            if (f._events[event] or f._allEvents) and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
        end
        local handler = T.aceEvents[event]
        if handler then
            local addon = T.addon
            if type(handler) == "string" then addon[handler](addon, event, ...) else handler(event, ...) end
        end
    end
    -- Run every OnUpdate script once (Ding Classic's send queue lives there).
    function T.tick(advance)
        T.now = T.now + (advance or 0)
        for _, f in ipairs(T.frames) do
            if f._scripts.OnUpdate then f._scripts.OnUpdate(f, advance or 0) end
        end
    end
    -- Simulate a hardware key press / world click.
    function T.keypress()
        for _, f in ipairs(T.frames) do if f._scripts.OnKeyDown then f._scripts.OnKeyDown(f, "W") end end
    end
    function T.worldclick()
        for _, fn in ipairs(env.WorldFrame._hooks.OnMouseDown or {}) do fn(env.WorldFrame, "LeftButton") end
    end

    -- ---------- time / build ----------
    T.now = 1000
    env.GetTime = function() return T.now end
    env.time = function() return 1800000000 end
    env.GetBuildInfo = function() return opts.version or "1.60.1", "71037", "Nov 2026", opts.toc or 16001 end
    env.WOW_PROJECT_ID = opts.projectId
    env.WOW_PROJECT_CAMELOT = opts.camelot
    env.WOW_PROJECT_MAINLINE = 1
    env.WOW_PROJECT_CLASSIC = 2
    env.WOW_PROJECT_BURNING_CRUSADE_CLASSIC = 5
    env.LE_PARTY_CATEGORY_HOME = 1
    env.LE_PARTY_CATEGORY_INSTANCE = 2
    env.C_Timer = { After = function(_, fn) end, NewTicker = function() return {} end }
    env.InCombatLockdown = function() return T.combat == true end
    env.issecretvalue = opts.noSecretApi and nil or function(v) return type(v) == "table" and v.__secret == true end
    env.issecure = function() return false end

    -- ---------- player / group / guild ----------
    T.player = opts.player or "Gabe"
    T.realm = opts.realm or "Dusklight"
    T.group = opts.group -- nil | "party" | "raid" | "instance"
    T.guild = opts.guild ~= false
    T.roster = opts.roster or {} -- { {name="Bob-Dusklight", level=30, note=""} }
    env.UnitName = function(u) if u == "player" then return T.player end return nil end
    env.UnitLevel = function(u) return T.level or 30 end
    T.guid = opts.guid or "Player-1-0001"
    env.UnitGUID = function(u) if u == "player" then return T.guid end return nil end
    env.UnitExists = function() return false end
    env.UnitIsUnit = function(a, b) return a == b end
    env.GetRealmName = function() return T.realm end
    env.GetNormalizedRealmName = function() return (T.realm:gsub("[%s%-']", "")) end
    env.IsInGroup = function(cat)
        if cat == env.LE_PARTY_CATEGORY_INSTANCE then return T.group == "instance" end
        return T.group ~= nil
    end
    env.IsInRaid = function() return T.group == "raid" end
    env.GetNumGroupMembers = function() return T.group and 2 or 0 end
    env.GetNumSubgroupMembers = function() return T.group and 1 or 0 end
    env.IsInGuild = function() return T.guild end
    env.GetNumGuildMembers = function() return #T.roster end
    env.GetGuildRosterInfo = function(i)
        local r = T.roster[i]; if not r then return nil end
        -- 17th return is the member's GUID (Retail/Forever).
        return r.name, "Member", 1, r.level or 30, "Priest", "Zone", r.note or "", "", true, 0, "PRIEST",
            0, 0, false, false, 0, r.guid
    end
    env.C_GuildInfo = { GuildRoster = function() end }

    -- ---------- chat ----------
    env.C_ChatInfo = {
        SendChatMessage = function(msg, chatType)
            if T.blockAuto and T.blockAuto[chatType] and not T.hardware then
                T.fire("ADDON_ACTION_BLOCKED", "DingClassic", "UNKNOWN()")
                return
            end
            table.insert(log.sends, { msg = msg, chatType = chatType })
        end,
    }
    env.SendChatMessage = nil
    env.ChatFrame_OpenChat = function(text)
        table.insert(log.opened, text)
        local box = newFrame("EditBox"); box._shown = true
        return box
    end
    env.ChatEdit_GetActiveWindow = function() return nil end
    env.StaticPopupDialogs = {}
    env.StaticPopup_Show = function(name) table.insert(log.popups, name) end
    env.print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end table.insert(log.prints, table.concat(t, " ")) end

    -- ---------- settings ----------
    if not opts.noSettings then
        local cat = { GetID = function() return 1 end }
        env.Settings = {
            RegisterCanvasLayoutCategory = function() return cat end,
            RegisterCanvasLayoutSubcategory = function() return cat end,
            RegisterAddOnCategory = function() end,
            OpenToCategory = function() end,
        }
    end
    env.C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function(_, f) if f == "Version" then return "test" end return nil end }
    env.GetAddOnMetadata = env.C_AddOns.GetAddOnMetadata

    -- ---------- Ace / LibStub ----------
    local localeTable
    local libs = {}
    libs["AceLocale-3.0"] = {
        NewLocale = function(_, _, locale, isDefault) localeTable = localeTable or {}; return localeTable end,
        GetLocale = function() return localeTable end,
    }
    libs["AceAddon-3.0"] = {
        NewAddon = function(_, name)
            local a = { name = name }
            function a:RegisterEvent(e, h) T.aceEvents[e] = h or e end
            function a:UnregisterEvent(e) T.aceEvents[e] = nil end
            function a:RegisterMessage() end
            function a:RegisterChatCommand(cmd, h) T.slash = T.slash or {}; T.slash[cmd] = h end
            function a:Print(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end table.insert(log.prints, table.concat(t, " ")) end
            T.addon = a
            return a
        end,
    }
    local function deepcopy(o) if type(o) ~= "table" then return o end local r = {} for k, v in pairs(o) do r[k] = deepcopy(v) end return r end
    libs["AceDB-3.0"] = { New = function(_, _, defaults) return { profile = deepcopy(defaults.profile), RegisterCallback = function() end, GetCurrentProfile = function() return "Default" end } end }
    libs["AceConfig-3.0"] = { RegisterOptionsTable = function(_, _, opts2) T.aceOptions = opts2 end }
    libs["AceConfigDialog-3.0"] = { AddToBlizOptions = function() end, Open = function() end }
    libs["AceConfigRegistry-3.0"] = { NotifyChange = function() end }
    libs["AceDBOptions-3.0"] = { GetOptionsTable = function() return {} end }
    env.LibStub = setmetatable({}, { __call = function(_, name, silent)
        if libs[name] then return libs[name] end
        if silent then return nil end
        error("LibStub: missing " .. tostring(name))
    end })

    return T
end

-- A value that behaves like a Midnight secret for issecretvalue().
function M.secret() return { __secret = true } end

return M
