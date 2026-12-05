-- Ding Classic offline test suite. Run from the addon folder:
--   lua5.1 tests/run.lua        (or any Lua 5.1-5.4)
-- Each scenario loads the addon files listed in DingClassic.toc into a fresh
-- environment with a mocked WoW API (tests/mock_wow.lua) and drives it with
-- fake events. No game client is needed.
local unpack = unpack or table.unpack

local function readFile(path)
    local f = assert(io.open(path, "rb")); local src = f:read("*a"); f:close()
    return (src:gsub("^\239\187\191", ""))
end

local function loadInto(env, path, ...)
    local src = readFile(path)
    local chunk
    if setfenv then
        chunk = assert(loadstring(src, "@" .. path)); setfenv(chunk, env)
    else
        chunk = assert(load(src, "@" .. path, "t", env))
    end
    return chunk(...)
end

local function tocFiles()
    local files = {}
    for line in (readFile("DingClassic.toc") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        if not line:match("^#") and line:match("%.lua$") then table.insert(files, (line:gsub("\\", "/"))) end
    end
    return files
end

local function newEnv()
    local env = {}
    for _, k in ipairs({ "assert", "error", "ipairs", "pairs", "next", "pcall", "xpcall", "select", "tonumber",
        "tostring", "type", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal", "string", "table",
        "math", "os", "io", "coroutine", "load", "loadstring", "setfenv" }) do env[k] = _G[k] end
    env.unpack = unpack
    env._G = env
    env.strsplit = function(sep, s, limit)
        local out, start = {}, 1
        while true do
            if limit and #out == limit - 1 then table.insert(out, s:sub(start)); break end
            local i, j = s:find(sep, start, true)
            if not i then table.insert(out, s:sub(start)); break end
            table.insert(out, s:sub(start, i - 1)); start = j + 1
        end
        return unpack(out)
    end
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.tinsert, env.tremove, env.format = table.insert, table.remove, string.format
    env.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
    env.geterrorhandler = function() return function(e) error(e, 2) end end
    return env
end

local mock = loadInto(newEnv(), "tests/mock_wow.lua")

local FOREVER = { projectId = 18, camelot = 18, toc = 16001 }
local CLASSIC_ERA = { projectId = 2, toc = 11509, version = "1.15.9", noSettings = true, noSecretApi = true }

-- Boots the addon in a fresh environment. setup(T, env) may adjust state
-- before ADDON_LOADED (e.g. saved variables).
local function boot(opts, setup)
    local env = newEnv()
    local T = mock.install(env, opts)
    if setup then setup(T, env) end
    local ns = {} -- WoW passes the same private table to every file of an addon
    for _, file in ipairs(tocFiles()) do loadInto(env, file, "DingClassic", ns) end
    T.fire("ADDON_LOADED", "DingClassic")
    local A = T.addon
    -- deterministic: no random gratz delay, every level announced
    A.db.profile.gratz.delayMin, A.db.profile.gratz.delayMax, A.db.profile.gratz.groupingTime = 0, 0, 0
    A.db.profile.levelInterval = 1
    return T, A, env
end

local function sendsTo(T, chatType)
    local n = 0
    for _, s in ipairs(T.log.sends) do if s.chatType == chatType then n = n + 1 end end
    return n
end
local function hardware(T, fn) T.hardware = true; fn(); T.hardware = false end

local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = xpcall(fn, debug and debug.traceback or tostring)
    if ok then passed = passed + 1; print("PASS " .. name)
    else failed = failed + 1; print("FAIL " .. name .. "\n" .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or "values differ") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

-- ---------------------------------------------------------------- detection
test("Forever is detected via WOW_PROJECT_CAMELOT and guild is click-only", function()
    local _, A = boot(FOREVER)
    eq(A.blockedChannels.GUILD, true)
end)

test("Classic Era sends guild automatically", function()
    local T, A = boot(CLASSIC_ERA)
    eq(A.blockedChannels.GUILD, nil)
    A.db.profile.channels.guild = true
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "GUILD"), 1)
end)

-- ---------------------------------------------------------------- Forever guild send modes
test("Forever: party sends at once, guild waits for a key press", function()
    local T, A = boot(FOREVER)
    T.group = "party"
    A.db.profile.channels.party, A.db.profile.channels.guild = true, true
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "PARTY"), 1, "party")
    eq(sendsTo(T, "GUILD"), 0, "guild before key")
    eq(#A.pendingChat, 1, "pending")
    eq(T.log.popups[1], "DINGCLASSIC_GUILD_MODE", "mode chooser shown once")
    hardware(T, T.keypress)
    eq(sendsTo(T, "GUILD"), 1, "guild after key")
    eq(#A.pendingChat, 0)
end)

test("Forever: a world click sends the pending guild message", function()
    local T, A = boot(FOREVER)
    A.db.profile.guildSendModeChosen = true
    A.db.profile.channels.guild = true
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    hardware(T, T.worldclick)
    eq(sendsTo(T, "GUILD"), 1)
end)

test("Forever: prefill mode opens the chat box with /g", function()
    local T, A = boot(FOREVER)
    A.db.profile.guildSendMode, A.db.profile.guildSendModeChosen = "prefill", true
    A.db.profile.channels.guild = true
    T.fire("PLAYER_LEVEL_UP", 31); T.tick(); T.tick()
    eq(#T.log.opened, 1, "chat box opened")
    assert(T.log.opened[1]:match("^/g Ding"), "opened text: " .. tostring(T.log.opened[1]))
    hardware(T, T.keypress)
    eq(sendsTo(T, "GUILD"), 0, "key press must not send in prefill mode")
end)

test("Forever: button mode ignores key presses", function()
    local T, A = boot(FOREVER)
    A.db.profile.guildSendMode, A.db.profile.guildSendModeChosen = "button", true
    A.db.profile.channels.guild = true
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    hardware(T, T.keypress); hardware(T, T.worldclick)
    eq(sendsTo(T, "GUILD"), 0)
    hardware(T, function() A:SendPending() end)
    eq(sendsTo(T, "GUILD"), 1, "/dc post sends")
end)

test("A late-blocked automatic send is queued instead of lost", function()
    local T, A = boot(FOREVER)
    T.group = "party"; T.blockAuto = { PARTY = true }
    A.db.profile.channels.party, A.db.profile.channels.guild = true, false
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "PARTY"), 0)
    eq(A.blockedChannels.PARTY, true)
    eq(#A.pendingChat, 1)
end)

-- ---------------------------------------------------------------- delayed ding
test("Ding in combat waits until combat ends", function()
    local T, A = boot(FOREVER)
    T.group = "party"; A.db.profile.channels.party, A.db.profile.channels.guild = true, false
    T.fire("PLAYER_REGEN_DISABLED")
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "PARTY"), 0, "during combat")
    T.fire("PLAYER_REGEN_ENABLED"); T.tick()
    eq(sendsTo(T, "PARTY"), 1, "after combat")
end)

test("A stale NPC flag (no dialog on screen) does not hold the ding back", function()
    local T, A = boot(FOREVER)
    T.group = "party"; A.db.profile.channels.party, A.db.profile.channels.guild = true, false
    T.fire("GOSSIP_SHOW") -- flag set, but GossipFrame is not shown
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "PARTY"), 1)
end)

test("Quest turn-in: ding waits for the quest window, QUEST_FINISHED releases it", function()
    local T, A, env = boot(FOREVER)
    T.group = "party"; A.db.profile.channels.party, A.db.profile.channels.guild = true, false
    T.fire("GOSSIP_SHOW"); env.QuestFrame._shown = true
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "PARTY"), 0, "while dialog open")
    env.QuestFrame._shown = false
    T.fire("QUEST_FINISHED"); T.tick()
    eq(sendsTo(T, "PARTY"), 1, "after quest window closed")
end)

test("NPC dialog closing during combat does not send until combat ends", function()
    local T, A, env = boot(FOREVER)
    T.group = "party"; A.db.profile.channels.party, A.db.profile.channels.guild = true, false
    T.fire("PLAYER_REGEN_DISABLED")
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    T.fire("QUEST_FINISHED"); T.tick()
    eq(sendsTo(T, "PARTY"), 0, "still in combat")
    T.fire("PLAYER_REGEN_ENABLED"); T.tick()
    eq(sendsTo(T, "PARTY"), 1)
end)

-- ---------------------------------------------------------------- channels
test("Dungeon finder group uses INSTANCE_CHAT", function()
    local T, A = boot(FOREVER)
    T.group = "instance"; A.db.profile.channels.party, A.db.profile.channels.guild = true, false
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "INSTANCE_CHAT"), 1)
    eq(sendsTo(T, "PARTY"), 0)
end)

test("Raid toggle governs raid groups", function()
    local T, A = boot(FOREVER)
    T.group = "raid"; A.db.profile.channels.party, A.db.profile.channels.raid, A.db.profile.channels.guild = true, false, false
    T.fire("PLAYER_LEVEL_UP", 31); T.tick()
    eq(sendsTo(T, "RAID"), 0, "raid toggle off")
end)

-- ---------------------------------------------------------------- names / opt-out / secrets
test("IsMe handles realms with spaces and secret names", function()
    local _, A = boot(FOREVER, function(T) T.realm = "Living Flame" end)
    eq(A:IsMe("Gabe-LivingFlame"), true)
    eq(A:IsMe("Gabe-Living Flame"), true)
    eq(A:IsMe("Gabe"), true)
    eq(A:IsMe("Bob-LivingFlame"), false)
    eq(A:IsMe(mock.secret()), false)
end)

test("[ng] opt-out matches a bare group name against Name-Realm", function()
    local _, A = boot(FOREVER, function(T) T.roster = { { name = "Bob-Dusklight", note = "alt [ng]" }, { name = "Carl-Dusklight" } } end)
    eq(A:IsPlayerOptedOut("Bob"), true)
    eq(A:IsPlayerOptedOut("Bob-Dusklight"), true)
    eq(A:IsPlayerOptedOut("Carl"), false)
end)

test("A secret achievement sender is ignored without errors", function()
    local T, A = boot(FOREVER)
    A.db.profile.gratz.achievementEnable = true
    T.fire("CHAT_MSG_GUILD_ACHIEVEMENT", "msg", mock.secret())
    T.fire("CHAT_MSG_ACHIEVEMENT", "msg", mock.secret())
    T.tick()
    eq(#T.log.sends + #A.pendingChat, 0)
end)

test("Event logger writes secret args as <secret>", function()
    local T, A = boot(FOREVER)
    A:SetDebugMode(true)
    T.fire("UNIT_IN_RANGE_UPDATE", "player", mock.secret())
    eq(A.db.profile.allEventsSeen.UNIT_IN_RANGE_UPDATE, "player, <secret>")
end)

-- Forever characters have a surname: chat and the guild roster say
-- "Gabe Dusklight" while UnitName("player") only returns "Gabe".
test("Forever surname: guild-wide level gratz never congratulates yourself", function()
    local T, A = boot(FOREVER, function(T)
        T.roster = {
            { name = "Gabe Dusklight", level = 39, guid = "Player-1-0001" },
            { name = "Bob Stone", level = 39, guid = "Player-1-0002" },
        }
    end)
    local g = A.db.profile.gratz
    g.guildLevelUpEnable, g.minLevel, g.levelInterval, g.channels.guild = true, 1, 1, true
    A.rosterReady = true
    A:CheckGuildMemberLevels()                       -- baseline
    T.roster[1].level, T.roster[2].level = 40, 40
    A:CheckGuildMemberLevels(); T.tick()
    local me, bob = 0, 0
    for _, p in ipairs(A.pendingChat) do
        if p.message:find("Gabe", 1, true) then me = me + 1 end
        if p.message:find("Bob", 1, true) then bob = bob + 1 end
    end
    eq(me, 0, "gratz to yourself")
    eq(bob, 1, "gratz to Bob")
end)

test("Forever surname: your own [ng] note is found by GUID", function()
    local _, A = boot(FOREVER, function(T)
        T.roster = { { name = "Gabe Dusklight", note = "[ng]", guid = "Player-1-0001" } }
    end)
    A:CheckGuildNoteOverride()
    eq(A.guildDisabledOverride, true)
end)

test("Forever surname: your own achievement message is ignored by GUID", function()
    local T, A = boot(FOREVER)
    A.db.profile.gratz.achievementEnable, A.db.profile.gratz.channels.guild = true, true
    T.fire("CHAT_MSG_GUILD_ACHIEVEMENT", "msg", "Gabe Dusklight", "", "", "", "", 0, 0, "", 0, 1, "Player-1-0001")
    T.tick()
    eq(#A.pendingChat + #T.log.sends, 0)
end)

-- ---------------------------------------------------------------- slash / options
test("/dc gratzstatus prints the status block", function()
    local T, A = boot(FOREVER)
    A:HandleSlashCommands("gratzstatus")
    local found = false
    for _, p in ipairs(T.log.prints) do if p:find("Gratz Status", 1, true) then found = true end end
    eq(found, true)
end)

test("Achievement gratz settings are hidden by default (Classic options)", function()
    local T, A = boot(CLASSIC_ERA)
    eq(A.db.profile.showAchievementGratz, false)
    local args = T.aceOptions and T.aceOptions.args and T.aceOptions.args.gratz and T.aceOptions.args.gratz.args
    assert(args, "gratz options registered")
    eq(args.gratzEnable.hidden(), true, "hidden by default")
    args.showAchievementGratz.set(nil, true)
    eq(args.gratzEnable.hidden(), false, "shown after toggle")
end)

test("Native settings register without errors on Forever", function()
    local _, A = boot(FOREVER)
    assert(A.nativeCategory, "native category registered")
end)

print(string.format("Ding Classic tests: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
