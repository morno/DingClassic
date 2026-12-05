-- Gratz.lua - gratz for other players (achievements, level ups) and guild welcome messages.

local _, ns = ...
local DingClassic = ns.addon
local IsSecretValue, GetGroupChannel, RealmKey = ns.IsSecretValue, ns.GetGroupChannel, ns.RealmKey

-- ===== Achievement gratz + guild welcome (ported from AutoGratzer) =====

-- Guild Roster Manager, if installed, manages its own roster/notes database. We only ever READ
-- the public note (for the opt-out tag below) and never write to it, so there's no conflict
-- with GRM's note-tagging features (alts, birthdays, etc). We don't rely on any GRM API for join
-- detection either - GRM doesn't currently expose one (their own GetJoinDates API stub is
-- unimplemented), so this is purely informational.
-- Checked live (not cached at OnInitialize) since addon load order isn't guaranteed - a cached
-- check could run before GRM has actually loaded yet and wrongly report it as absent.
function DingClassic:IsGRMLoaded()
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded("Guild_Roster_Manager") and true or false
    elseif IsAddOnLoaded then
        return IsAddOnLoaded("Guild_Roster_Manager") and true or false
    end
    return false
end

-- Compares a chat sender name (possibly "Name-Realm") against the local player.
-- Is this player me? The GUID is checked first whenever the caller has one:
-- WoW Forever characters have a surname, so chat and the guild roster say
-- "Gabe Dusklight" while UnitName("player") only returns "Gabe" - names alone
-- can't be trusted there. Name matching is the fallback (it also accepts the
-- full name once it has been learned from the roster, see RememberMyFullName).
local function IsUsableGUID(guid)
    return guid ~= nil and guid ~= "" and not IsSecretValue(guid)
end

function DingClassic:IsMe(nameString, guid)
    if IsUsableGUID(guid) then
        local myGuid = UnitGUID("player")
        if myGuid then return guid == myGuid end
    end
    if not nameString or IsSecretValue(nameString) or nameString == "" then return false end
    local name, server = strsplit("-", nameString, 2)
    local myName = UnitName("player")
    if name ~= myName and name ~= self.myFullName then return false end
    if not server or server == "" then return true end
    local myRealm = (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName()
    return RealmKey(server) == RealmKey(myRealm)
end

-- Learns the player's full (surname) name from a roster/chat entry whose GUID is ours.
function DingClassic:RememberMyFullName(nameString, guid)
    if nameString and not IsSecretValue(nameString) and IsUsableGUID(guid) and guid == UnitGUID("player") then
        self.myFullName = (strsplit("-", nameString))
    end
end

-- Schedules an auto-message (gratz or welcome) to fire via sendFn, after a random delay
-- between delayMin/delayMax (for that "not instant/robotic" feel). Unlike the old throttle,
-- which just DROPPED a message that landed too soon after another one - the bug where two
-- people dinging close together meant only one of them got a message - this instead spaces
-- messages out on a shared timeline: if the random slot would land less than groupingTime
-- after the previous scheduled message, it gets pushed later instead of skipped. Every message
-- still eventually sends, nothing is ever silently lost, they're just spread out over time.
function DingClassic:ScheduleGratzSend(sendFn, delayMin, delayMax)
    local groupingTime = (self.db.profile.gratz.groupingTime or 0) / 1000
    delayMin = (delayMin or 0) / 1000
    delayMax = (delayMax or 0) / 1000
    if delayMax < delayMin then delayMax = delayMin end

    local now = GetTime()
    local randomDelay = (delayMax > 0) and (delayMin + math.random() * (delayMax - delayMin)) or 0
    local earliestSlot = math.max(self.nextGratzSendTime or 0, now)
    local sendAt = math.max(now + randomDelay, earliestSlot)

    self.nextGratzSendTime = sendAt + groupingTime

    -- Always via our own OnUpdate queue so the send never inherits another addon's taint.
    self:RunClean(sendFn, math.max(sendAt - now, 0))
end

-- Substitutes "%s" (player name) and/or "%d" (level) in a message template - same convention
-- the ding messages already use "%d" for. Leaves parts untouched when there's nothing to fill in.
function DingClassic:FormatMessage(template, playerName, level)
    local message = template
    if playerName and message:find("%s", 1, true) then
        message = message:gsub("%%s", playerName)
    end
    if level and message:find("%d", 1, true) then
        message = message:gsub("%%d", tostring(level))
    end
    return message
end

-- source: "GUILD" or "GROUP" (party/raid, whichever you're actually in).
-- messageTemplate/level are optional overrides, used by the group-level-up gratz below;
-- achievement gratz just uses the normal gratz.message with no level.
-- Note: no shared "enable" gate here on purpose - each caller checks its OWN toggle
-- (achievementEnable / levelUpEnable / guildLevelUpEnable) before calling this, so the
-- Gratz & Welcome checkboxes are fully independent of each other.
function DingClassic:SendGratz(source, playerName, messageTemplate, level)
    local channel, allowed
    if source == "GUILD" then
        channel = "GUILD"
        allowed = self.db.profile.gratz.channels.guild and IsInGuild()
    else
        local toggle
        channel, toggle = GetGroupChannel()
        allowed = channel ~= nil and self.db.profile.gratz.channels[toggle]
    end

    if not allowed then return end

    local template = messageTemplate or self.db.profile.gratz.message or "Gratzzz"
    local message = self:FormatMessage(template, playerName, level)
    self:ScheduleGratzSend(function() self:SendChat(message, channel) end,
        self.db.profile.gratz.delayMin, self.db.profile.gratz.delayMax)
end

-- Chat event args after the event name: msg, sender, ..., guid is the 12th.
function DingClassic:OnChatMsgGuildAchievement(_, msg, sender, _, _, _, _, _, _, _, _, _, guid)
    if not self.db.profile.gratz.achievementEnable then return end
    if not sender or IsSecretValue(sender) then return end
    if self:IsMe(sender, guid) then return end
    if self.guildDisabledOverride then return end
    if self:IsPlayerOptedOut(sender, guid) then return end
    self:SendGratz("GUILD", (strsplit("-", sender)))
end

function DingClassic:OnChatMsgAchievement(_, msg, sender, _, _, _, _, _, _, _, _, _, guid)
    if not self.db.profile.gratz.achievementEnable then return end
    if not sender or IsSecretValue(sender) then return end
    if self:IsMe(sender, guid) then return end
    if self:IsPlayerOptedOut(sender, guid) then return end
    self:SendGratz("GROUP", (strsplit("-", sender)))
end

-- ===== Congratulate party/raid members when THEY level up =====
-- There's no Blizzard event for "another player leveled up" directly, but UNIT_LEVEL fires for
-- any tracked unit (which includes your party/raid members) when their level actually changes.
-- We keep a baseline of each group member's last-known level: GROUP_ROSTER_UPDATE only ever
-- SEEDS that baseline silently (so joining a group, or someone leveling while you were apart,
-- never triggers a false gratz), while UNIT_LEVEL compares against it and fires only on a real
-- increase witnessed live.
function DingClassic:SeedGroupMemberLevel(unit)
    if not UnitExists(unit) or UnitIsUnit(unit, "player") then return end
    local name = UnitName(unit)
    local level = UnitLevel(unit)
    if not name or not level or level <= 0 then return end
    self.groupMemberLevels[name] = level
end

function DingClassic:OnGroupRosterUpdate()
    self.groupMemberLevels = self.groupMemberLevels or {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            self:SeedGroupMemberLevel("raid" .. i)
        end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do
            self:SeedGroupMemberLevel("party" .. i)
        end
    else
        wipe(self.groupMemberLevels)
    end
end

function DingClassic:OnUnitLevel(_, unit)
    if not unit or not (unit:match("^party%d") or unit:match("^raid%d")) then return end
    if not UnitExists(unit) or UnitIsUnit(unit, "player") then return end

    local name = UnitName(unit)
    local level = UnitLevel(unit)
    if not name or not level or level <= 0 then return end

    self.groupMemberLevels = self.groupMemberLevels or {}
    local previous = self.groupMemberLevels[name]
    self.groupMemberLevels[name] = level

    if previous and level > previous and self.db.profile.gratz.levelUpEnable
        and level >= (self.db.profile.gratz.minLevel or 1)
        and level % (self.db.profile.gratz.levelInterval or 1) == 0
        and not self:IsPlayerOptedOut(name, UnitGUID(unit)) then
        self:SendGratz("GROUP", (strsplit("-", name)), self.db.profile.gratz.levelUpMessage, level)
    end
end

-- Per-player opt-out: looks up ANY guild member's own public note (by name, "Name" or
-- "Name-Realm" as returned by GetGuildRosterInfo) and returns true if it contains "[ng]".
-- This is what actually lets an individual member exclude THEMSELVES from being congratulated -
-- checked against whoever a gratz/welcome message is ABOUT, not against the addon owner.
-- Matched by GUID when the caller has one (on WoW Forever a group member's
-- UnitName is just "Bob" while the roster says "Bob Stone"), else by name.
function DingClassic:IsPlayerOptedOut(name, guid)
    local useGuid = IsUsableGUID(guid)
    if not useGuid and (not name or IsSecretValue(name)) then return false end
    -- Group members come without a realm ("Name"), roster entries with one ("Name-Realm").
    local bareName = not useGuid and not name:find("-", 1, true)
    for index = 1, GetNumGuildMembers() do
        local rosterName, _, _, _, _, _, note = GetGuildRosterInfo(index)
        local rosterGuid = select(17, GetGuildRosterInfo(index))
        local match
        if useGuid then
            match = rosterGuid == guid
        else
            match = rosterName and (rosterName == name or (bareName and strsplit("-", rosterName) == name))
        end
        if match then
            note = (note or ""):lower()
            return note:find("[ng]", 1, true) ~= nil
        end
    end
    return false
end

-- Lets the addon OWNER specifically silence the whole addon (guild welcome + guild-wide level
-- gratz) by putting the tag "[ng]" in THEIR OWN public note - handy for an officer to flip off
-- without needing to open the options UI. For any OTHER member wanting to opt just themselves
-- out of being congratulated, see IsPlayerOptedOut above.
function DingClassic:CheckGuildNoteOverride()
    for index = 1, GetNumGuildMembers() do
        local name, _, _, _, _, _, note = GetGuildRosterInfo(index)
        local guid = select(17, GetGuildRosterInfo(index))
        self:RememberMyFullName(name, guid)
        if self:IsMe(name, guid) then
            note = (note or ""):lower()
            self.guildDisabledOverride = note:find("[ng]", 1, true) ~= nil
            return
        end
    end
end

-- Detects real new guild members by diffing the roster, instead of pattern-matching a
-- locale-dependent system chat string. A name can only appear in GetGuildRosterInfo() once
-- that person has actually accepted the invite, so this can't fire before they've accepted -
-- and since self.rosterReady gates this until 5s after login, someone who joined while we were
-- offline is folded into the first snapshot silently, with no retroactive welcome.
--
-- Two guards against a welcome-message storm to the WHOLE guild:
--  1) If we're not currently in a guild at all (e.g. right after a Hardcore death drops us
--     from the guild), we leave the last known roster snapshot completely untouched instead of
--     wiping it to {} - otherwise rejoining later would make every existing member look "new".
--  2) Even while in a guild, if a large batch of names appear "new" in one diff (rejoining,
--     a guild transfer, any other roster resync) that's not individual people joining one at a
--     time - we adopt the new baseline silently without welcoming any of them.
local GUILD_WELCOME_MASS_JOIN_THRESHOLD = 3

function DingClassic:CheckNewGuildMembers()
    if not IsInGuild() then
        return
    end

    local currentMembers = {}
    for index = 1, GetNumGuildMembers() do
        local name = GetGuildRosterInfo(index)
        if name then
            currentMembers[name] = true
        end
    end

    if self.rosterReady and self.knownGuildMembers and not self.guildDisabledOverride
        and self.db.profile.guildWelcome.enable then
        local newNames = {}
        for name in pairs(currentMembers) do
            if not self.knownGuildMembers[name] then
                table.insert(newNames, name)
            end
        end

        if #newNames > 0 and #newNames <= GUILD_WELCOME_MASS_JOIN_THRESHOLD then
            for _, name in ipairs(newNames) do
                if not self:IsPlayerOptedOut(name) then
                    self:GuildWelcome((strsplit("-", name)))
                end
            end
        elseif #newNames > GUILD_WELCOME_MASS_JOIN_THRESHOLD and self.db.profile.debugMode then
            self:Print(string.format(
                "|cff00ff00[DEBUG]|r Skipped welcome for %d guild members that appeared at once (roster resync, not individual joins).",
                #newNames
            ))
        end
    end

    self.knownGuildMembers = currentMembers
end

-- Guild-wide level-up gratz: works for ANY guild member, not just people in your party/raid.
-- Same technique Guild Roster Manager itself uses internally for its own level-up log (diffing
-- GetGuildRosterInfo's level field against a stored baseline) - there's no event for "a guild
-- member (who I'm not grouped with) leveled up", so periodically re-checking the roster on
-- GUILD_ROSTER_UPDATE is the only way to catch it. self.rosterReady gates this the same way as
-- CheckNewGuildMembers, so the first roster load after login never floods gratz for the whole guild.
function DingClassic:CheckGuildMemberLevels()
    self.knownGuildMemberLevels = self.knownGuildMemberLevels or {}

    for index = 1, GetNumGuildMembers() do
        local name, _, _, level, _, _, note = GetGuildRosterInfo(index)
        local guid = select(17, GetGuildRosterInfo(index))
        if name and level and level > 0 then
            local previous = self.knownGuildMemberLevels[name]

            if previous and level > previous then
                local optedOut = ((note or ""):lower()):find("[ng]", 1, true) ~= nil

                if self.db.profile.debugMode then
                    self:Print(string.format(
                        "|cff00ff00[DEBUG]|r %s: %d -> %d | rosterReady=%s guildLevelUpEnable=%s override=%s optedOut=%s",
                        name, previous, level, tostring(self.rosterReady),
                        tostring(self.db.profile.gratz.guildLevelUpEnable), tostring(self.guildDisabledOverride),
                        tostring(optedOut)
                    ))
                end

                if self.rosterReady and not self.guildDisabledOverride
                    and self.db.profile.gratz.guildLevelUpEnable
                    and level >= (self.db.profile.gratz.minLevel or 1)
                    and level % (self.db.profile.gratz.levelInterval or 1) == 0
                    and not self:IsMe(name, guid)
                    and not optedOut then
                    self:SendGratz("GUILD", (strsplit("-", name)), self.db.profile.gratz.levelUpMessage, level)
                end
            end

            self.knownGuildMemberLevels[name] = level
        end
    end
end

function DingClassic:GuildWelcome(playerName)
    local message = self:FormatMessage(self.db.profile.guildWelcome.message or "Welcome :D", playerName)
    self:ScheduleGratzSend(function() self:SendChat(message, "GUILD") end,
        self.db.profile.guildWelcome.delayMin, self.db.profile.guildWelcome.delayMax)
end

function DingClassic:OnGuildRosterUpdate()
    self:CheckGuildNoteOverride()
    self:CheckNewGuildMembers()
    self:CheckGuildMemberLevels()
end
