-- Chat.lua - sending chat messages, including WoW Forever's click/key-to-send queue for guild chat.

local _, ns = ...
local DingClassic = ns.addon
local IsForeverClient = ns.IsForeverClient

-- ===== Chat/roster API compatibility =====
-- Blizzard deprecated the global SendChatMessage (11.2.0) in favour of C_ChatInfo.SendChatMessage,
-- and moved GuildRoster into C_GuildInfo. Resolve whichever exists at call time and never let a
-- failed send throw - in debug mode the failure is printed instead.
-- Taint note: a chat send can be silently BLOCKED (ADDON_ACTION_BLOCKED, attributed to whichever
-- addon last tainted the running code - we saw "Auctionator") when it runs from a code path that
-- inherited someone else's taint, e.g. a C_Timer callback created inside a GUILD_ROSTER_UPDATE
-- handler. pcall can't see that (the blocked call just returns), so ALL sends are queued and
-- executed from our OWN frame's OnUpdate, which only carries Ding Classic's own execution context.
DingClassic.sendQueue = {}
DingClassic.sendBlocked = nil

local sendFrame = CreateFrame("Frame")
sendFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
local blockedReports = 0
sendFrame:SetScript("OnEvent", function(_, _, blockedAddon, blockedFunc)
    local info = tostring(blockedAddon) .. ": " .. tostring(blockedFunc)
    local during = "other"
    if DingClassic.sendingNow then
        DingClassic.sendBlocked = info
        during = "chat send"
    elseif DingClassic.rosterNow then
        DingClassic.rosterBlockedNow = info
        during = "guild roster refresh"
    elseif DingClassic.lastAutoSend and GetTime() - DingClassic.lastAutoSend.t < 1 then
        -- The block can arrive AFTER the send call has returned (seen on Forever),
        -- so the check in SendChat misses it and every later send gets blocked
        -- too. Catch it here: that channel goes click/key-only for the session
        -- and the dropped message is parked for sending.
        local last = DingClassic.lastAutoSend
        DingClassic.lastAutoSend = nil
        DingClassic.blockedChannels[last.channel] = true
        DingClassic:QueuePending(last.message, last.channel)
        during = "chat send (late)"
    end
    -- debug only, max 6 per session: shows what each blocked call was (WoW often blames the wrong addon)
    if blockedReports < 6 and DingClassic.db and DingClassic.db.profile.debugMode then
        blockedReports = blockedReports + 1
        DingClassic:Print("|cffff0000[DEBUG]|r ADDON_ACTION_BLOCKED (" .. info .. ") during: " .. during)
    end
end)
sendFrame:SetScript("OnUpdate", function()
    local queue = DingClassic.sendQueue
    if #queue == 0 then return end
    local now = GetTime()
    local i = 1
    while i <= #queue do
        local item = queue[i]
        if item.at <= now then
            table.remove(queue, i)
            DingClassic.inCleanContext = true
            local ok, err = pcall(item.fn)
            DingClassic.inCleanContext = false
            if not ok and DingClassic.db and DingClassic.db.profile.debugMode then
                DingClassic:Print("|cffff0000[DEBUG]|r Queued action failed: " .. tostring(err))
            end
        else
            i = i + 1
        end
    end
end)

-- Runs fn from our own OnUpdate after `delay` seconds (0 = next frame).
function DingClassic:RunClean(fn, delay)
    table.insert(self.sendQueue, { at = GetTime() + (delay or 0), fn = fn })
end

-- WoW Forever (and Retail since 12.1.5) silently DROP chat that an addon sends without a real
-- key press / click (the call is blocked with ADDON_ACTION_BLOCKED, regardless of whose taint).
-- So: the first time an automatic send is blocked we remember that channel as "click-only"
-- for the session, park the message in self.pendingChat, and show a small "Send" button. One
-- click (or /dc post) = one hardware event = one message actually sent.
DingClassic.pendingChat = {}
DingClassic.blockedChannels = {}
DingClassic.pendingNoticeShown = {}

-- WoW Forever (Interface 16xxx) is known to drop automatic guild chat, so
-- don't even try (each try is another ADDON_ACTION_BLOCKED in BugSack).
if IsForeverClient() then
    DingClassic.blockedChannels.GUILD = true
    DingClassic.blockedChannels.OFFICER = true
end
local PENDING_MAX, PENDING_MAX_AGE = 10, 300

function DingClassic:UpdatePostButton()
    -- drop stale entries so we never post an old "gratz" minutes later
    local now = GetTime()
    for i = #self.pendingChat, 1, -1 do
        if now - self.pendingChat[i].t > PENDING_MAX_AGE then table.remove(self.pendingChat, i) end
    end

    local count = #self.pendingChat
    if not self.postButton then
        if count == 0 then return end
        local ok, btn = pcall(CreateFrame, "Button", "DingClassicPostButton", UIParent, "UIPanelButtonTemplate")
        if not ok or not btn then return end
        btn:SetSize(190, 28)
        btn:SetFrameStrata("DIALOG")
        local pos = self.db and self.db.profile.postPos
        if pos then btn:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else btn:SetPoint("CENTER", UIParent, "CENTER", 0, 180) end
        btn:SetMovable(true)
        btn:SetClampedToScreen(true)
        btn:RegisterForClicks("LeftButtonUp")
        btn:RegisterForDrag("RightButton")
        btn:SetScript("OnDragStart", function(f) f:StartMoving() end)
        btn:SetScript("OnDragStop", function(f)
            f:StopMovingOrSizing()
            local point, _, relPoint, x, y = f:GetPoint()
            if self.db then self.db.profile.postPos = { point, relPoint, x, y } end
        end)
        btn:SetScript("OnClick", function() self:SendPending() end)
        btn:SetScript("OnEnter", function(f)
            GameTooltip:SetOwner(f, "ANCHOR_BOTTOM")
            local item = self.pendingChat[1]
            GameTooltip:SetText("Ding Classic")
            if item then GameTooltip:AddLine("[" .. item.channel .. "] " .. item.message, 1, 1, 1, true) end
            GameTooltip:AddLine("Left-click: send. Right-drag: move.", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.postButton = btn
    end

    if count == 0 then
        self.postButton:Hide()
    else
        self.postButton:SetText("Ding Classic: send (" .. count .. ")")
        self.postButton:Show()
    end
end

function DingClassic:QueuePending(message, channel)
    if #self.pendingChat >= PENDING_MAX then table.remove(self.pendingChat, 1) end
    table.insert(self.pendingChat, { message = message, channel = channel, t = GetTime() })
    local mode = self:GetGuildSendMode()
    if self.db and not self.db.profile.guildSendModeChosen then
        -- First time: let the player pick how these messages should go out.
        self:ShowGuildModeChooser()
    elseif not self.pendingNoticeShown[channel] then
        self.pendingNoticeShown[channel] = true
        local L = self.L or {}
        local how = (mode == "prefill") and (L["PENDING_HOW_PREFILL"] or "The chat box opens with the text - press Enter to send it")
            or (mode == "button") and (L["PENDING_HOW_BUTTON"] or "Click the Ding Classic button (or type /dc post) to send it")
            or (L["PENDING_HOW_AUTO"] or "Your next key press or click in the game world sends it (or click the Ding Classic button / type /dc post)")
        self:Print(string.format(L["PENDING_NOTICE"] or "This game version only allows %s chat from a key press or click. %s: %s  (Change with /dc guildmode.)",
            channel, how, message))
    elseif self.db and self.db.profile.debugMode then
        self:Print("|cff888888[DEBUG]|r Queued [" .. channel .. ", mode " .. mode .. "]: " .. message)
    end
    if mode == "auto" then self:EnsureKeyCatcher() end
    self:UpdatePostButton()
    if mode == "prefill" then self:RunClean(function() self:TryPrefill() end, 0) end
end

function DingClassic:GetGuildSendMode()
    local mode = self.db and self.db.profile.guildSendMode
    if mode == "prefill" or mode == "button" then return mode end
    return "auto"
end

function DingClassic:SetGuildSendMode(mode)
    self.db.profile.guildSendMode = mode
    self.db.profile.guildSendModeChosen = true
    self.pendingNoticeShown = {}
    local L = self.L or {}
    local text = (mode == "prefill") and (L["GUILD_MODE_SET_PREFILL"] or "press Enter in the chat box")
        or (mode == "button") and (L["GUILD_MODE_SET_BUTTON"] or "the Ding Classic button / /dc post only")
        or (L["GUILD_MODE_SET_AUTO"] or "next key press or click in the game world")
    self:Print(string.format(L["GUILD_MODE_SET"] or "Guild messages will be sent with: %s. Change any time with /dc guildmode or in the settings.", text))
    if mode == "auto" then self:EnsureKeyCatcher() end
    if mode == "prefill" then self:RunClean(function() self:TryPrefill() end, 0) end
    self:UpdatePostButton()
end

-- One-time choice. The popup's buttons are clicks (hardware events), so in
-- "auto" mode the first waiting message is sent right away from that click.
function DingClassic:ShowGuildModeChooser()
    if not StaticPopupDialogs or not StaticPopup_Show then return end
    if not StaticPopupDialogs.DINGCLASSIC_GUILD_MODE then
        local L = self.L or {}
        StaticPopupDialogs.DINGCLASSIC_GUILD_MODE = {
            text = L["GUILD_MODE_POPUP"] or ("Ding Classic\n\nWoW Forever only lets addons post in guild chat right after a key press or click."
                .. " How should Ding Classic send its guild messages?\n\n"
                .. "|cffffd100Key / click|r: sent with your next key press or click in the game world (recommended).\n"
                .. "|cffffd100Enter|r: the chat box opens with the text, you press Enter.\n"
                .. "|cffffd100Button|r: only when you click the Ding Classic button.\n\n"
                .. "You can change this later with /dc guildmode."),
            button1 = L["GUILD_MODE_BTN_AUTO"] or "Key / click",
            button2 = L["GUILD_MODE_BTN_PREFILL"] or "Enter",
            button3 = L["GUILD_MODE_BTN_BUTTON"] or "Button",
            OnAccept = function()
                DingClassic:SetGuildSendMode("auto")
                if #DingClassic.pendingChat > 0 then DingClassic:SendPending() end
            end,
            OnCancel = function(_, _, reason)
                if reason == "clicked" then DingClassic:SetGuildSendMode("prefill") end
            end,
            OnAlt = function() DingClassic:SetGuildSendMode("button") end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = false,
            preferredIndex = 3,
        }
    end
    StaticPopup_Show("DINGCLASSIC_GUILD_MODE")
end

-- "prefill" mode: open the chat box with the slash command + text for the
-- first waiting message; Blizzard's own chat code sends it when the player
-- presses Enter. Never overwrites a chat box the player is already typing in,
-- and waits for combat to end. The next message opens once that box closes.
local CHAT_SLASH = { GUILD = "/g ", OFFICER = "/o ", PARTY = "/p ", RAID = "/ra ", INSTANCE_CHAT = "/i " }

function DingClassic:TryPrefill()
    if self:GetGuildSendMode() ~= "prefill" or #self.pendingChat == 0 or self.prefillOpen then return end
    if InCombatLockdown and InCombatLockdown() then return end -- OnCombatEnd retries
    local getActive = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
    local active = getActive and getActive()
    if active and active.IsShown and active:IsShown() then
        self:RunClean(function() self:TryPrefill() end, 2) -- player is typing; try again shortly
        return
    end
    local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
    if not open then return end
    local item = table.remove(self.pendingChat, 1)
    local ok, box = pcall(open, (CHAT_SLASH[item.channel] or "/g ") .. item.message)
    self:UpdatePostButton()
    if not ok then
        table.insert(self.pendingChat, 1, item)
        return
    end
    if type(box) == "table" and box.HookScript then
        self.prefillOpen = true
        self.prefillHooked = self.prefillHooked or {}
        if not self.prefillHooked[box] then
            self.prefillHooked[box] = true
            box:HookScript("OnHide", function()
                if self.prefillOpen then
                    self.prefillOpen = false
                    self:RunClean(function() self:TryPrefill() end, 0.5)
                end
            end)
        end
    end
end

-- An invisible frame that sees every key press and passes it on to the game
-- untouched (SetPropagateKeyboardInput). A key press is a hardware event, so
-- the next one - moving, casting, anything - sends one pending message.
-- Not parented to UIParent so it also works with the UI hidden (Alt+Z).
-- SetPropagateKeyboardInput is protected in combat, so the frame is only
-- created out of combat; pending messages also wait for combat to end.
function DingClassic:EnsureKeyCatcher()
    if self.keyCatcher then return true end
    if InCombatLockdown and InCombatLockdown() then return false end
    local f = CreateFrame("Frame", "DingClassicKeyCatcher")
    if not (f.EnableKeyboard and f.SetPropagateKeyboardInput) then return false end
    f:EnableKeyboard(true)
    f:SetPropagateKeyboardInput(true)
    f:SetScript("OnKeyDown", function()
        if #self.pendingChat > 0 and self:GetGuildSendMode() == "auto"
            and not (InCombatLockdown and InCombatLockdown()) then
            self:SendPending()
        end
    end)
    f:Show()
    self.keyCatcher = f

    -- A click on the 3D world (ground, NPC, mob, camera drag) is a hardware
    -- event too, so it can carry the pending message as well. HookScript runs
    -- after Blizzard's own handler and doesn't replace it. (The GLOBAL_MOUSE_DOWN
    -- *event* does NOT count - tested on Forever 2026-11-24.)
    if WorldFrame and WorldFrame.HookScript and not self.worldClickHooked then
        self.worldClickHooked = true
        WorldFrame:HookScript("OnMouseDown", function()
            if #self.pendingChat > 0 and self:GetGuildSendMode() == "auto"
                and not (InCombatLockdown and InCombatLockdown()) then
                self:SendPending()
            end
        end)
    end
    return true
end

-- Called from the button / slash command, i.e. from a real hardware event.
function DingClassic:SendPending()
    local item = table.remove(self.pendingChat, 1)
    if not item then self:UpdatePostButton() return end
    self.userInitiated = true
    local ok = self:SendChat(item.message, item.channel)
    self.userInitiated = false
    if not ok then
        table.insert(self.pendingChat, 1, item)
        self:Print("Still blocked - could not send to " .. item.channel .. ". Run /dc apicheck and report this.")
    end
    self:UpdatePostButton()
end

-- Sends one chat message. Tries C_ChatInfo.SendChatMessage first, then the deprecated global; a
-- blocked call counts as a failure. Automatic sends are queued to our own OnUpdate (taint, see
-- above); a block on an automatic send flips that channel to click-only mode.
function DingClassic:SendChat(message, channel)
    if not self.inCleanContext and not self.userInitiated then
        self:RunClean(function() self:SendChat(message, channel) end, 0)
        return true
    end

    if not self.userInitiated and self.blockedChannels[channel] then
        self:QueuePending(message, channel)
        return false
    end

    local candidates = {}
    if C_ChatInfo and C_ChatInfo.SendChatMessage then table.insert(candidates, { "C_ChatInfo.SendChatMessage", C_ChatInfo.SendChatMessage }) end
    if SendChatMessage then table.insert(candidates, { "SendChatMessage", SendChatMessage }) end
    local debugMode = self.db and self.db.profile.debugMode

    if #candidates == 0 then
        if debugMode then self:Print("|cffff0000[DEBUG]|r No chat send function available on this client.") end
        return false
    end

    for _, c in ipairs(candidates) do
        self.sendBlocked = nil
        self.sendingNow = true
        local ok, err = pcall(c[2], message, channel)
        self.sendingNow = false
        if ok and not self.sendBlocked then
            if not self.userInitiated then
                self.lastAutoSend = { channel = channel, message = message, t = GetTime() }
            end
            if debugMode then
                self:Print("|cff888888[DEBUG]|r Sent to " .. tostring(channel) .. " via " .. c[1] .. ": " .. tostring(message))
            end
            return true
        end
        if debugMode then
            self:Print("|cffff0000[DEBUG]|r " .. c[1] .. " to " .. tostring(channel) .. " failed: " .. tostring(self.sendBlocked or err))
        end
        if self.sendBlocked and not self.userInitiated then
            -- blocked without a hardware event: switch this channel to click-to-send, no retry
            self.blockedChannels[channel] = true
            self:QueuePending(message, channel)
            return false
        end
    end
    return false
end

function DingClassic:RequestGuildRoster()
    local fn = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
    if not fn or self.rosterRefreshBlocked then return false end
    self.rosterBlockedNow = nil
    self.rosterNow = true
    pcall(fn)
    self.rosterNow = false
    if self.rosterBlockedNow then
        -- Blocked calls spam BugGrabber on every attempt, so stop asking for this session.
        self.rosterRefreshBlocked = true
        if self.db and self.db.profile.debugMode then
            self:Print("|cffff0000[DEBUG]|r Guild roster refresh is blocked on this client - automatic refresh disabled. "
                .. "Guild-wide level gratz will only update when WoW refreshes the roster itself.")
        end
        return false
    end
    return true
end
