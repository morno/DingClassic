-- DingClassic.lua - core: addon object, shared helpers, saved variables,
-- initialisation, your own level-up ding and slash commands.
--
-- The rest of the addon is split into Chat.lua (sending + WoW Forever's
-- click-to-send handling), Options.lua (settings UI), Gratz.lua (gratz and
-- guild welcome) and Debug.lua (event logger). They share the addon object
-- and the helpers below through the addon's private table (ns).

local addonName, ns = ...
local DingClassic = LibStub("AceAddon-3.0"):NewAddon(addonName, "AceEvent-3.0", "AceConsole-3.0")
ns.addon = DingClassic

-- BUG WORKAROUND: this bundled AceAddon-3.0's ADDON_LOADED handler calls
-- OnInitialize on ANY addon's ADDON_LOADED event (only a small hardcoded
-- Blizzard-internal blocklist is excluded) instead of waiting for THIS
-- addon's own ADDON_LOADED. That means OnInitialize can fire before our own
-- SavedVariables (DingClassicDB) have actually been populated from disk by
-- the client - we'd create a fresh/default table, and when the real saved
-- data loads moments later the global gets replaced out from under us, so
-- nothing we do afterwards ever reaches what actually gets saved at logout.
-- Fix: don't name our setup function "OnInitialize" (so AceAddon's automatic,
-- wrongly-timed call finds nothing to run), and instead register our own
-- ADDON_LOADED listener that checks the addon name explicitly, exactly like
-- Warcraft Wiki's own SavedVariables example recommends.
local dcLoadFrame = CreateFrame("Frame")
dcLoadFrame:RegisterEvent("ADDON_LOADED")
dcLoadFrame:SetScript("OnEvent", function(_, _, loadedName)
    if loadedName == addonName then
        DingClassic:RealOnInitialize()
    end
end)

-- ===== Shared helpers =====

-- Forever reports WOW_PROJECT_ID == WOW_PROJECT_CAMELOT (18), confirmed in
-- game 2026-11-24. The interface range (16xxx) is only a fallback for a client
-- that doesn't define the constant.
local function IsForeverClient()
    if WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID ~= nil then
        return WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
    end
    local toc = select(4, GetBuildInfo()) or 0
    return toc >= 16000 and toc < 20000
end

-- True for Midnight-style "secret" values (some event args, e.g. chat senders
-- inside instances), which can't be string-processed by addon code.
local function IsSecretValue(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, secret = pcall(issecretvalue, v)
    return ok and secret and true or false
end

-- Which group channel to use right now, and which toggle ("raid"/"party")
-- governs it. Dungeon finder / battleground groups must use INSTANCE_CHAT -
-- PARTY/RAID don't reach them.
local function GetGroupChannel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT", IsInRaid() and "raid" or "party"
    elseif IsInRaid() then
        return "RAID", "raid"
    elseif IsInGroup() then
        return "PARTY", "party"
    end
    return nil, nil
end

-- Realm names come both as "Living Flame" (GetRealmName) and "LivingFlame"
-- (guild roster / chat senders): compare them without spaces, dashes or apostrophes.
local function RealmKey(realm)
    return realm and (realm:gsub("[%s%-']", "")):lower() or nil
end
-- Does this client have the modern Settings API (Retail / "Forever")?
-- We check for the exact functions we use rather than WOW_PROJECT_ID, since
-- that constant isn't guaranteed to reflect a new client flavor correctly.
-- Every known Classic-family client (Classic Era, Anniversary, TBC, Wrath,
-- Cata, MoP Classic, ...) reports one of these WOW_PROJECT_* constants. We
-- explicitly exclude all of them so those clients always keep using the
-- old, proven Ace3+AceDB path - even if Blizzard ever backports the modern
-- Settings API to them (feature-detection alone would otherwise wrongly
-- switch them to the new native/no-AceDB path meant for Forever/Retail).
local function IsClassicFamily()
    return (WOW_PROJECT_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC)
        or (WOW_PROJECT_BURNING_CRUSADE_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC)
        or (WOW_PROJECT_WRATH_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_WRATH_CLASSIC)
        or (WOW_PROJECT_CATACLYSM_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_CATACLYSM_CLASSIC)
        or (WOW_PROJECT_MISTS_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC)
        or false
end

local function HasNativeSettingsAPI()
    if IsClassicFamily() then
        return false
    end
    return Settings
        and Settings.RegisterCanvasLayoutCategory
        and Settings.RegisterCanvasLayoutSubcategory
        and Settings.RegisterAddOnCategory
        and true or false
end

-- Shared with the other files through the private addon table.
ns.IsForeverClient = IsForeverClient
ns.IsSecretValue = IsSecretValue
ns.GetGroupChannel = GetGroupChannel
ns.RealmKey = RealmKey
ns.IsClassicFamily = IsClassicFamily
ns.HasNativeSettingsAPI = HasNativeSettingsAPI

-- Picks a random ding message from the selected pool (nil if the pool is empty/missing).
function DingClassic:PickDingMessage(level)
    local pool = self.messagePools and self.messagePools[self.db.profile.selectedMessagePool]
    if not pool or #pool == 0 then return nil end
    return (pool[math.random(#pool)]:gsub("%%d", tostring(level)))
end

local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local AceDB = LibStub("AceDB-3.0")
local LDB = LibStub("LibDataBroker-1.1", true)
local LDBIcon = LDB and LibStub("LibDBIcon-1.0", true)

-- Ensure global namespace is initialized
_G.DINGCLASSIC = _G.DINGCLASSIC or {}

function DingClassic:GetMetadata(field, fallback)
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        return C_AddOns.GetAddOnMetadata("DingClassic", field) or fallback
    elseif GetAddOnMetadata then
        return GetAddOnMetadata("DingClassic", field) or fallback
    else
        return fallback
    end
end

function DingClassic:GetAddonVersion()
    return self.version or "Unknown"
end

function DingClassic:GetAddonAuthor()
    return self.author or "Unknown"
end

function DingClassic:LoadLocalization()
    -- Ensure AceLocale is available
    local AceLocale = LibStub("AceLocale-3.0", true)
    if not AceLocale then
        error("AceLocale-3.0 is not available. Ensure all dependencies are properly included.")
    end

    -- Load localization data
    _G.DINGCLASSIC.L = AceLocale:GetLocale("DingClassic", true)
    if not _G.DINGCLASSIC.L then
        error("Localization for DingClassic not loaded. Ensure the localization file is included.")
    end

    -- Use the LOCALES table from L
    self.availableLocales = _G.DINGCLASSIC.L["LOCALES"] or {}
end

function DingClassic:DebugAvailableLocales()
    if not self.availableLocales or next(self.availableLocales) == nil then
        self:Print("No available locales found.")
        return
    end

    self:Print("Available Locales:")
    for locale in pairs(self.availableLocales) do
        self:Print("- " .. locale)
    end
end

-- Fills in any keys missing from dst using src, recursing into sub-tables.
-- Never overwrites a value the user (or a previous session) already set.
local function DeepMergeDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            DeepMergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

-- Lightweight, AceDB-free SavedVariables handling for Retail/Forever: a plain
-- global table, same approach Wowhead Looter and Auctionator use. No profile
-- switching (this addon has never exposed that in its UI anyway) - every
-- value is written directly into this table so there's no read-through
-- defaults metatable involved anywhere in the chain.
-- Returns a stable key identifying the current character, e.g. "Brossann-Area52".
local function GetCharKey()
    return UnitName("player") .. "-" .. GetRealmName()
end

function DingClassic:CreateNativeDB(defaults)
    local raw = _G["DingClassicDB"]
    if type(raw) ~= "table" then
        raw = {}
        _G["DingClassicDB"] = raw
    end
    if type(raw.profile) ~= "table" then
        raw.profile = {}
    end
    DeepMergeDefaults(raw.profile, defaults.profile)

    if type(raw.charProfiles) ~= "table" then raw.charProfiles = {} end
    if type(raw.charUsesOwnProfile) ~= "table" then raw.charUsesOwnProfile = {} end

    local charKey = GetCharKey()
    local activeProfile = raw.profile -- default: shared account-wide profile

    if raw.charUsesOwnProfile[charKey] then
        if type(raw.charProfiles[charKey]) ~= "table" then
            raw.charProfiles[charKey] = {}
        end
        DeepMergeDefaults(raw.charProfiles[charKey], defaults.profile)
        activeProfile = raw.charProfiles[charKey]
    end

    return {
        profile = activeProfile,
        raw = raw,
        charKey = charKey,
        GetCurrentProfile = function()
            return raw.charUsesOwnProfile[charKey] and (charKey .. " (character-specific)") or "Default (account-wide)"
        end,
    }
end

function DingClassic:RealOnInitialize()
    -- DEBUG: raw dump of the global SavedVariables table at the exact moment
    -- our ADDON_LOADED handler fires, before anything (including
    -- CreateNativeDB/AceDB) touches it. Only runs if Debug Mode was on in
    -- the last saved profile (checked directly on the raw table, since
    -- self.db doesn't exist yet at this point).
    do
        local raw = _G["DingClassicDB"]
        if type(raw) == "table" and raw.profile and raw.profile.debugMode then
            print("|cff00ffff[DC DEBUG @ RealOnInitialize]|r type = " .. type(raw))
            local function dump(t, indent)
                indent = indent or ""
                for k, v in pairs(t) do
                    if type(v) == "table" then
                        print("|cff00ffff[DC DEBUG]|r " .. indent .. tostring(k) .. " = {")
                        dump(v, indent .. "  ")
                        print("|cff00ffff[DC DEBUG]|r " .. indent .. "}")
                    else
                        print("|cff00ffff[DC DEBUG]|r " .. indent .. tostring(k) .. " = " .. tostring(v))
                    end
                end
            end
            dump(raw)
        end
    end

    -- Load localization
    self.version = self:GetMetadata("Version", "1.0.13")
    self.author = self:GetMetadata("Author", "Morno")    
    self:LoadLocalization()
    self.L = _G.DINGCLASSIC.L

    self.groupMemberLevels = {}

    local defaults = {
        profile = {
            enable = true,
            selectedMessagePool = "Default",
            selectedLocale = "enUS",
            -- How chat that WoW Forever only allows from a key press/click (guild)
            -- gets sent: "auto" = next key press or world click, "prefill" = chat
            -- box opens with the text and the player presses Enter, "button" = only
            -- the Ding Classic button / /dc post. Asked once (guildSendModeChosen).
            guildSendMode = "auto",
            guildSendModeChosen = false,
            -- Achievement gratz only fires on clients that announce achievements in
            -- chat (not WoW Forever, Classic Era or TBC Anniversary), so its settings
            -- are hidden unless the player asks to see them.
            showAchievementGratz = false,
            levelInterval = 1,
            channels = {
                party = true,
                guild = true,
                raid = false,
            },
            debugMode = false,
            eventLog = {},
            allEventsSeen = {},
            -- Ported from AutoGratzer: congratulate guild/party/raid members on achievements,
            -- and welcome new members to the guild.
            gratz = {
                achievementEnable = false,
                message = "Gratzzz %s!",
                levelUpEnable = true,
                guildLevelUpEnable = true,
                minLevel = 1, -- only send level up gratz once the new level is at least this high
                levelInterval = 1, -- only send level up gratz on levels that are a multiple of this
                levelUpMessage = "Congrats %s, now level %d!",
                delayMin = 1000,     -- ms, random delay range so messages don't fire instantly/robotically
                delayMax = 3500,     -- ms
                groupingTime = 6000, -- ms, minimum gap between two auto-messages (throttle)
                channels = {
                    guild = true,
                    party = false,
                    raid = false,
                },
            },
            guildWelcome = {
                enable = false,
                message = "Welcome %s :D",
                delayMin = 1000, -- ms, random delay range, independent from gratz.delayMin/Max
                delayMax = 3500, -- ms
            },
            minimap = {
                hide = false,
            },
        },
    }

    -- Retail/Forever: skip AceDB entirely and manage SavedVariables ourselves
    -- with a plain global table (same approach as Wowhead Looter/Auctionator),
    -- since AceDB's own load-back-from-disk hasn't been reliable on this beta.
    -- Classic Era/older clients: keep using AceDB as before.
    if HasNativeSettingsAPI() then
        self.db = self:CreateNativeDB(defaults)
    else
        self.db = AceDB:New("DingClassicDB", defaults, true)
    end

    -- Load message pools dynamically from localization
    self.messagePools = {
        Default = self.L["MESSAGE_Default"] or {},
        Funny = self.L["MESSAGE_Funny"] or {},
        HardCore = self.L["MESSAGE_HardCore"] or {},
        Lore = self.L["MESSAGE_Lore"] or {},
    }

    -- Register options
    self:RegisterOptions()

    if self.db.profile.debugMode then
        self:StartEventSniffer()
    end

    -- Add minimap button
    if LDB and LDBIcon then
        local dataObject = LDB:NewDataObject("DingClassic", {
            type = "launcher",
            text = "DingClassic",
            icon = "Interface\\AddOns\\DingClassic\\Icons\\DingClassic-16x16.tga",
            OnClick = function(_, button)
                if button == "LeftButton" then
                    if self.nativeCategory then
                        self:OpenNativeSettings()
                    else
                        AceConfigDialog:Open("DingClassic")
                    end
                end
            end,
            OnTooltipShow = function(tooltip)
                tooltip:AddLine("DingClassic")
                tooltip:AddLine("|cffeda55fClick|r to open settings.")
            end,
        })
        LDBIcon:Register("DingClassic", dataObject, self.db.profile.minimap)
    end

    -- Print load message
    print(string.format("|cFF00FF00[DingClassic]:|r Addon loaded successfully! Version: %s", DingClassic:GetAddonVersion()))

    -- Register slash commands
    self:RegisterChatCommand("dc", "HandleSlashCommands")
    self:RegisterChatCommand("ding", "HandleSlashCommands")
    self:RegisterChatCommand("dingclassic", "HandleSlashCommands")
    self:RegisterChatCommand("dcl", "DebugAvailableLocales")

    -- Register level-up event
    self:RegisterEvent("PLAYER_LEVEL_UP", "OnPlayerLevelUp")

    -- Register combat and interaction events
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnCombatStart")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnCombatEnd")
    self:RegisterEvent("GOSSIP_SHOW", "OnNPCInteraction")
    self:RegisterEvent("GOSSIP_CLOSED", "OnNPCInteractionEnd")
    -- Turning in a quest via gossip hands over to the quest frame, and modern
    -- clients don't always fire GOSSIP_CLOSED for that.
    self:RegisterEvent("QUEST_FINISHED", "OnNPCInteractionEnd")
    if C_PlayerInteractionManager then
        self:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "OnNPCInteractionEnd")
    end

    -- Register achievement-gratz and guild-welcome events (ported from AutoGratzer)
    self:RegisterEvent("CHAT_MSG_GUILD_ACHIEVEMENT", "OnChatMsgGuildAchievement")
    self:RegisterEvent("CHAT_MSG_ACHIEVEMENT", "OnChatMsgAchievement")
    self:RegisterEvent("GUILD_ROSTER_UPDATE", "OnGuildRosterUpdate")

    -- Congratulate party/raid members when they level up
    self:RegisterEvent("GROUP_ROSTER_UPDATE", "OnGroupRosterUpdate")
    self:RegisterEvent("UNIT_LEVEL", "OnUnitLevel")

    -- Ask for a fresh guild roster and give it a few seconds to fully stream in before we start
    -- diffing it for new members - otherwise a partial roster on login could look like everyone
    -- "just joined" and trigger false welcome messages. Anyone who joined while we were offline
    -- gets folded into this first snapshot silently (no retroactive welcome).
    self.rosterReady = false
    self:RequestGuildRoster()
    C_Timer.After(5, function() self.rosterReady = true end)

    -- Blizzard doesn't reliably push fresh guild roster data (level, notes, etc.) on its own -
    -- GUILD_ROSTER_UPDATE can go a long time between real refreshes unless something actively
    -- asks for one. Guild Roster Manager does this itself (that's why its own level-up log
    -- above showed roughly a minute of lag between the real level-up and the log entry). We
    -- request our own refresh every 30s so guild-wide level-up gratz doesn't lag arbitrarily
    -- long behind an actual level-up.
    C_Timer.NewTicker(30, function() if IsInGuild() then self:RequestGuildRoster() end end)

    -- Register AceDB callbacks for profile changes (Classic/Ace3 path only -
    -- the lightweight native DB has no callback system, nor needs one)
    if self.db.RegisterCallback then
        self.db.RegisterCallback(self, "OnProfileChanged", "RefreshOptions")
        self.db.RegisterCallback(self, "OnProfileCopied", "RefreshOptions")
        self.db.RegisterCallback(self, "OnProfileReset", "RefreshOptions")
    end

    self.delayedMessage = nil
end

function DingClassic:SendLevelUpMessage(level)
    -- Use the player's current level if the level is not provided
    level = level or UnitLevel("player")

    if not self.db.profile.enable then
        self:Print(self.L["DISABLED_WARNING"] or "Ding Classic is currently disabled.")
        return
    end

    if self.db.profile.debugMode then
        self:Print("|cff888888[DEBUG]|r Leveled up to " .. tostring(level) .. ". Building ding message...")
    end

    local message = self:PickDingMessage(level)
    if not message then
        self:Print("The selected message pool is empty - nothing to send.")
        return
    end

    -- Check for combat or NPC interaction delays
    if self.inCombat or self:IsInteractingWithNPC() then
        self.delayedMessage = message
        if self.db.profile.debugMode then
            self:Print("|cff888888[DEBUG]|r In combat or talking to an NPC - message delayed until that ends.")
        end
        return
    end

    -- Send message to allowed channels
    self:SendToAllowedChannels(message)
end

function DingClassic:SendToAllowedChannels(message)
    -- Party/Raid/Guild have no Blizzard restriction on automated chat sends.
    local sentAnywhere = false
    local debugMode = self.db.profile.debugMode

    if self.db.profile.channels.guild then
        if IsInGuild() then
            self:SendChat(message, "GUILD")
            sentAnywhere = true
        elseif debugMode then
            self:Print("|cff888888[DEBUG]|r Guild channel is enabled, but you're not in a guild - nothing sent there.")
        end
    end

    local groupChannel, groupToggle = GetGroupChannel()
    if groupChannel and self.db.profile.channels[groupToggle] then
        self:SendChat(message, groupChannel)
        sentAnywhere = true
    elseif debugMode then
        if self.db.profile.channels.raid and not IsInRaid() and self.db.profile.channels.party and not IsInGroup() then
            self:Print("|cff888888[DEBUG]|r Party/Raid channels are enabled, but you're not in a group - nothing sent there.")
        elseif self.db.profile.channels.raid and not IsInRaid() and not self.db.profile.channels.party then
            self:Print("|cff888888[DEBUG]|r Raid channel is enabled, but you're not in a raid - nothing sent there.")
        elseif self.db.profile.channels.party and not IsInGroup() and not self.db.profile.channels.raid then
            self:Print("|cff888888[DEBUG]|r Party channel is enabled, but you're not in a group - nothing sent there.")
        end
    end

    if not sentAnywhere then
        if debugMode then
            self:Print("|cff888888[DEBUG]|r Leveled up, but the message wasn't sent to any chat channel (printed locally only):")
        end
        self:Print(message)
    end
end

function DingClassic:OnPlayerLevelUp(_, level)
    level = level or UnitLevel("player")

    if not self.db.profile.enable then
        self:Print(self.L["DISABLED_WARNING"] or "Ding Classic is currently disabled.")
        return
    end

    local interval = self.db.profile.levelInterval or 1
    if interval > 1 and level % interval ~= 0 then
        return
    end

    self:SendLevelUpMessage(level)
end

function DingClassic:OnCombatStart()
    self.inCombat = true
end

function DingClassic:OnCombatEnd()
    self.inCombat = false
    if #self.pendingChat > 0 then
        if self:GetGuildSendMode() == "auto" then self:EnsureKeyCatcher() end
        if self:GetGuildSendMode() == "prefill" then self:RunClean(function() self:TryPrefill() end, 0) end
    end
    self:FlushDelayedMessage()
end

-- Sends the ding held back by combat/NPC dialog, but only once NEITHER applies.
function DingClassic:FlushDelayedMessage()
    if self.delayedMessage and not self.inCombat and not self:IsInteractingWithNPC() then
        local message = self.delayedMessage
        self.delayedMessage = nil
        if self.db.profile.debugMode then
            self:Print("|cff888888[DEBUG]|r Combat/NPC dialog over - sending the delayed ding message now.")
        end
        self:SendToAllowedChannels(message)
    end
end

function DingClassic:OnNPCInteraction()
    self.interactingWithNPC = true
end

function DingClassic:OnNPCInteractionEnd()
    self.interactingWithNPC = false
    self:FlushDelayedMessage()
end

-- The flag only counts while an NPC dialog is actually on screen, so a
-- missing close event can't hold the ding back forever.
function DingClassic:IsInteractingWithNPC()
    if not self.interactingWithNPC then return false end
    local function shown(f) return f and f.IsShown and f:IsShown() end
    if shown(GossipFrame) or shown(QuestFrame) then return true end
    self.interactingWithNPC = false
    return false
end

function DingClassic:HandleSlashCommands(input)
    local rawInput = input or "" -- keep original case for message text
    input = input and input:lower() or "" -- Ensure input is a string

    if input == "" then
        -- Open the options page if no argument or "settings" is provided
        if self.nativeCategory then
            self:OpenNativeSettings()
        else
            AceConfigDialog:Open("DingClassic")
        end
    elseif input:match("^setmsg%s") then
        local kind = input:match("^setmsg%s+(%a+)")
        local text = rawInput:match("^%s*[Ss][Ee][Tt][Mm][Ss][Gg]%s+%a+%s+(.+)$")
        if kind == "gratz" and text then
            self.db.profile.gratz.message = text
            self:Print("Gratz message set to: " .. text)
        elseif kind == "levelup" and text then
            self.db.profile.gratz.levelUpMessage = text
            self:Print("Level Up message set to: " .. text)
        elseif kind == "welcome" and text then
            self.db.profile.guildWelcome.message = text
            self:Print("Welcome message set to: " .. text)
        else
            self:Print("Usage: /dc setmsg <gratz|levelup|welcome> <text>")
        end
    elseif input:match("^showallevents") then
        local filter = input:match("^showallevents%s+(.+)$")
        self:ShowAllEvents(filter)
    elseif input == "showlog" then
        self:ShowDebugLog()
    elseif input == "clearallevents" then
        self:ClearAllEvents()
    elseif input == "clearlog" then
        self:ClearDebugLog()
    elseif input == "post" then
        self:SendPending()
    elseif input == "guildmode" then
        self:ShowGuildModeChooser()
    elseif input == "gratzstatus" then
        self:PrintGratzStatus()
    elseif input == "autotest" then
        self.blockedChannels = {}
        self:Print("Automatic chat sending will be tried again on the next message.")
    elseif input == "apicheck" then
        local function yn(v) return v and "|cff00ff00yes|r" or "|cffff0000no|r" end
        self:Print("=== API check ===")
        self:Print("C_ChatInfo.SendChatMessage: " .. yn(C_ChatInfo and C_ChatInfo.SendChatMessage))
        self:Print("SendChatMessage (global): " .. yn(SendChatMessage))
        self:Print("C_GuildInfo.GuildRoster: " .. yn(C_GuildInfo and C_GuildInfo.GuildRoster))
        self:Print("GuildRoster (global): " .. yn(GuildRoster))
        self:Print("GetNumGuildMembers / GetGuildRosterInfo: " .. yn(GetNumGuildMembers) .. " / " .. yn(GetGuildRosterInfo))
        self:Print("IsInGuild: " .. tostring(IsInGuild()) .. ", guild members: " .. tostring(GetNumGuildMembers and GetNumGuildMembers() or "n/a"))
    elseif input == "github" then
        self:Print("Ding Classic on GitHub: https://github.com/morno/DingClassic")
    elseif input == "showmsg" then
        self:Print("Gratz message: " .. tostring(self.db.profile.gratz.message))
        self:Print("Level Up message: " .. tostring(self.db.profile.gratz.levelUpMessage))
        self:Print("Welcome message: " .. tostring(self.db.profile.guildWelcome.message))
    elseif input == "dumpdb" then
        self:Print("enable=" .. tostring(self.db.profile.enable)
            .. " debugMode=" .. tostring(self.db.profile.debugMode)
            .. " locale=" .. tostring(self.db.profile.selectedLocale)
            .. " pool=" .. tostring(self.db.profile.selectedMessagePool)
            .. " interval=" .. tostring(self.db.profile.levelInterval))
        self:Print("channels: party=" .. tostring(self.db.profile.channels.party)
            .. " guild=" .. tostring(self.db.profile.channels.guild)
            .. " raid=" .. tostring(self.db.profile.channels.raid))
        local mm = self.db.profile.minimap
        self:Print("minimap: hide=" .. tostring(mm.hide) .. " minimapPos=" .. tostring(mm.minimapPos))
        local g = self.db.profile.gratz
        self:Print("gratz: achievementEnable=" .. tostring(g.achievementEnable)
            .. " levelUpEnable=" .. tostring(g.levelUpEnable)
            .. " guildLevelUpEnable=" .. tostring(g.guildLevelUpEnable)
            .. " minLevel=" .. tostring(g.minLevel)
            .. " levelInterval=" .. tostring(g.levelInterval))
        self:Print("gratz channels: guild=" .. tostring(g.channels.guild)
            .. " party=" .. tostring(g.channels.party)
            .. " raid=" .. tostring(g.channels.raid))
        local w = self.db.profile.guildWelcome
        self:Print("guildWelcome: enable=" .. tostring(w.enable))
        self:Print("profile key in use: " .. tostring(self.db:GetCurrentProfile()))
    elseif input:match("test") then
        local levelInput = tonumber(input:match("test%s+(%d+)")) -- Extract level if provided
        -- typed slash command = real key press, so send directly (counts as a hardware event)
        self.userInitiated = true
        pcall(self.SendLevelUpMessage, self, levelInput or UnitLevel("player"))
        self.userInitiated = false
    elseif input:match("sniffevents") then
        self:SetDebugMode(true)
    elseif input:match("checklevels") then
        self:Print("Forcing a guild roster level check now...")
        self:CheckGuildMemberLevels()
    else
        -- Print available commands for invalid input
        self:Print("Available commands: /dc, /dc test, /dc gratzstatus, /dc apicheck, /dc post, /dc guildmode, /dc autotest, /dc checklevels, /dc setmsg <gratz|levelup|welcome> <text>, /dc showmsg, /dc dumpdb, /dc sniffevents, /dc showlog, /dc clearlog, /dc showallevents [filter], /dc clearallevents, /dc github")
    end
end

-- Debug helper: dumps every condition that gates guild-wide level-up gratz, so we can see
-- exactly which one is blocking it without having to wait for (and guess about) a real event.
function DingClassic:PrintGratzStatus()
    self:Print("=== Gratz Status ===")
    self:Print("gratz.achievementEnable: " .. tostring(self.db.profile.gratz.achievementEnable))
    self:Print("gratz.guildLevelUpEnable: " .. tostring(self.db.profile.gratz.guildLevelUpEnable))
    self:Print("gratz.channels.guild: " .. tostring(self.db.profile.gratz.channels.guild))
    self:Print("IsInGuild(): " .. tostring(IsInGuild()))
    self:Print("self.rosterReady: " .. tostring(self.rosterReady))
    self:Print("self.guildDisabledOverride: " .. tostring(self.guildDisabledOverride))
    self:Print("self.nextGratzSendTime: " .. tostring(self.nextGratzSendTime) .. " (now: " .. tostring(GetTime()) .. ")")
    local count = 0
    for _ in pairs(self.knownGuildMemberLevels or {}) do count = count + 1 end
    self:Print("Tracked guild member levels: " .. count .. " / GetNumGuildMembers(): " .. tostring(GetNumGuildMembers()))
end

function DingClassic:SendMessageToAllowedChannels(message)
    -- Only used by the manual test paths (button / slash command), so we're inside a real
    -- click or key press: send directly instead of via the queue so that hardware event counts.
    self.userInitiated = true
    local ok, err = pcall(self.SendToAllowedChannels, self, message)
    self.userInitiated = false
    if not ok then self:Print("Send failed: " .. tostring(err)) end
end
