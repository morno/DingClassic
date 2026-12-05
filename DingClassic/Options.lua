-- Options.lua - settings UI: Ace3 options (Classic) and the native Settings panel (Retail/Forever).

local _, ns = ...
local DingClassic = ns.addon
local IsForeverClient, HasNativeSettingsAPI = ns.IsForeverClient, ns.HasNativeSettingsAPI
local AceConfig = LibStub("AceConfig-3.0")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")
local AceDB = LibStub("AceDB-3.0")
local AceDBOptions = LibStub("AceDBOptions-3.0")
local LDB = LibStub("LibDataBroker-1.1", true)
local LDBIcon = LDB and LibStub("LibDBIcon-1.0", true)

function DingClassic:GetOptions()
    local profiles = AceDBOptions:GetOptionsTable(self.db)
    local L = self.L

    return {
        name = function()
            local version = self:GetAddonVersion()
            return (L["TITLE"] or "Ding Classic Options") .. " |cff00ff00(v" .. version .. ")|r"
        end,
        type = "group",
        args = {
            general = {
                type = "group",
                name = L["TABS_GENERAL"] or "General",
                desc = L["TABS_GENERAL_DESC"] or "General Settings",
                order = 1,
                args = {
                    enable = {
                        type = "toggle",
                        name = L["ENABLE"] or "Enable Ding Messages",
                        desc = L["ENABLE_DESC"] or "Toggle ding messages on or off.",
                        get = function() return self.db.profile.enable end,
                        set = function(_, value) self.db.profile.enable = value end,
                    },
                    minimap = {
                        type = "toggle",
                        name = L["HIDE_MINIMAP"] or "Hide Minimap Button",
                        desc = L["HIDE_MINIMAP_DESC"] or "Toggle the minimap button on or off.",
                        hidden = function() return not LDBIcon end,
                        get = function() return self.db.profile.minimap.hide end,
                        set = function(_, value)
                            self.db.profile.minimap.hide = value
                            if LDBIcon then
                                if value then
                                    LDBIcon:Hide("DingClassic")
                                else
                                    LDBIcon:Show("DingClassic")
                                end
                            end
                        end,
                    },
                    locale = {
                        type = "select",
                        name = L["LOCALE_LABEL"] or "Select Locale",
                        desc = L["LOCALE_DESC"] or "Choose the language for the addon.",
                        values = function()
                            return self.availableLocales
                        end,
                        get = function() return self.db.profile.selectedLocale end,
                        set = function(_, value)
                            self.db.profile.selectedLocale = value
                            ReloadUI() -- Reload the UI to apply the locale
                        end,
                    },
                    debugMode = {
                        type = "toggle",
                        name = L["DEBUG"] or "Enable Debug Mode",
                        desc = L["DEBUG_DESC"] or "Prints extra [DEBUG] trace lines to chat when gratz/welcome logic runs, to help diagnose why a message did or didn't send.",
                        get = function() return self.db.profile.debugMode end,
                        set = function(_, value) self:SetDebugMode(value) end,
                        order = 10,
                    },
                },
            },
            options = {
                type = "group",
                name = L["TABS_OPTIONS"] or "Options",
                desc = L["TABS_OPTIONS_DESC"] or "Options Settings",
                order = 2,
                args = {
                    messagePool = {
                        type = "select",
                        name = L["POOL_LABEL"] or "Select Message Pool",
                        desc = L["POOL_DESC"] or "Choose a set of messages for level-up announcements.",
                        values = function()
                            local pools = {}
                            for poolName in pairs(self.messagePools) do
                                pools[poolName] = poolName
                            end
                            return pools
                        end,
                        get = function() return self.db.profile.selectedMessagePool end,
                        set = function(_, value) self.db.profile.selectedMessagePool = value end,
                        order = 1, -- Top of the Options tab
                    },
                    testButton = {
                        type = "execute",
                        name = L["TEST"] or "Test Ding Message",
                        desc = L["TEST_DESC"] or "Send a random test ding message from the selected pool.",
                        func = function()
                            if not DingClassic.db.profile.enable then
                                DingClassic:Print(L["DISABLED_WARNING"] or "Ding Classic is currently disabled.")
                                return
                            end
                            
                            local level = UnitLevel("player")
                            local message = DingClassic:PickDingMessage(level)
                            if not message then
                                DingClassic:Print("The selected message pool is empty.")
                                return
                            end
                            DingClassic:SendMessageToAllowedChannels(message)
                        end,
                        order = 2, -- Below "Select Message Pool"
                    },
                    interval = {
                        type = "select",
                        name = "Ding Interval",
                        desc = "Choose how often to send ding messages",
                        values = {
                            [1] = "Every Level",
                            [5] = "Every 5 Levels",
                            [10] = "Every 10 Levels",
                        },
                        get = function() return self.db.profile.levelInterval or 1 end,
                        set = function(_, value) self.db.profile.levelInterval = value end,
                        order = 3,
                    },
                    channels = {
                        type = "multiselect",
                        name = self.L["CHANNELS"] or "Channels",
                        desc = self.L["CHANNELS_DESC"] or "Select the channels to send the message to.",
                        values = {
                            party = self.L["PARTY"] or "Party",
                            guild = self.L["GUILD"] or "Guild",
                            raid = self.L["RAID"] or "Raid",
                        },
                        get = function(_, key)
                            return self.db.profile.channels[key]
                        end,
                        set = function(_, key, value)
                            self.db.profile.channels[key] = value
                        end,
                        order = 4,
                    },
                    channels_note = {
                        type = "description",
                        name = self.L["CHANNELS_NOTE"] or "Note: on WoW Forever, guild messages need a key press or click to send (see /dc guildmode). Party and raid send automatically.",
                        fontSize = "medium",
                        order = 4.1,
                    },
                    previewSection = {
                        type = "group",
                        name = L["PREVIEW_SECTION"] or "Message Preview",
                        desc = L["PREVIEW_SECTION_DESC"] or "Preview random messages from the selected pool.",
                        inline = true, -- Make this visually a box
                        order = 4, -- Place Preview Section at the bottom
                        args = {
                            messagePreview = {
                                type = "description",
                                name = function()
                                    local poolName = self.db.profile.selectedMessagePool
                                    local pool = self.messagePools[poolName] or {}

                                    if #pool == 0 then
                                        return self.L["NO_MESSAGES"] or "No messages available in the selected pool."
                                    end

                                    local previewMessages = {}
                                    local indicesUsed = {}

                                    while #previewMessages < math.min(4, #pool) do
                                        local randomIndex = math.random(1, #pool)
                                        if not indicesUsed[randomIndex] then
                                            indicesUsed[randomIndex] = true
                                            local message = pool[randomIndex]

                                            if type(message) == "string" then
                                                table.insert(previewMessages, message)
                                            else
                                                table.insert(previewMessages, "Invalid message entry")
                                            end
                                        end
                                    end

                                    return table.concat(previewMessages, "\n")
                                end,
                                fontSize = "medium",
                                order = 1,
                            },
                            refreshPreviewButton = {
                                type = "execute",
                                name = self.L["REFRESH_PREV"] or "Refresh Preview",
                                desc = self.L["REFRESH_PREV_DESC"] or "Refresh the displayed messages from the current pool.",
                                func = function()
                                    AceConfigRegistry:NotifyChange("DingClassic")
                                end,
                                order = 2, -- Right below the preview
                            },
                        },
                    },
                },
            },
            gratz = {
                type = "group",
                name = L["TABS_GRATZ"] or "Gratz & Welcome",
                desc = L["TABS_GRATZ_DESC"] or "Achievement congratulations and guild welcome messages (ported from AutoGratzer).",
                order = 1.5,
                args = {
                    showAchievementGratz = {
                        type = "toggle",
                        name = L["SHOW_ACHIEVEMENT_GRATZ"] or "Show Achievement Gratz Settings",
                        desc = L["SHOW_ACHIEVEMENT_GRATZ_DESC"] or "Achievement gratz only works on game versions that announce achievements in chat (not WoW Forever, Classic Era or TBC Anniversary), so its settings are hidden by default.",
                        get = function() return self.db.profile.showAchievementGratz end,
                        set = function(_, value) self.db.profile.showAchievementGratz = value end,
                        width = "full",
                        order = 0.5,
                    },
                    gratzHeader = {
                        type = "header",
                        name = L["GRATZ_HEADER"] or "Achievement Gratz",
                        hidden = function() return not self.db.profile.showAchievementGratz end,
                        order = 1,
                    },
                    gratzEnable = {
                        type = "toggle",
                        name = L["GRATZ_ENABLE"] or "Enable Achievement Gratz",
                        desc = L["GRATZ_ENABLE_DESC"] or "Automatically congratulate guild/party/raid members when they earn an achievement.",
                        get = function() return self.db.profile.gratz.achievementEnable end,
                        set = function(_, value) self.db.profile.gratz.achievementEnable = value end,
                        hidden = function() return not self.db.profile.showAchievementGratz end,
                        order = 2,
                    },
                    gratzMessage = {
                        type = "input",
                        name = L["GRATZ_MESSAGE"] or "Gratz Message",
                        desc = L["GRATZ_MESSAGE_DESC"] or "The message sent when someone earns an achievement.",
                        get = function() return self.db.profile.gratz.message end,
                        set = function(_, value) self.db.profile.gratz.message = value end,
                        hidden = function() return not self.db.profile.showAchievementGratz end,
                        width = "full",
                        order = 3,
                    },
                    gratzChannels = {
                        type = "multiselect",
                        name = L["GRATZ_CHANNELS"] or "Gratz Channels",
                        desc = L["GRATZ_CHANNELS_DESC"] or "Select which channels get achievement gratz.",
                        values = {
                            guild = L["GUILD"] or "Guild",
                            party = L["PARTY"] or "Party",
                            raid = L["RAID"] or "Raid",
                        },
                        get = function(_, key) return self.db.profile.gratz.channels[key] end,
                        set = function(_, key, value) self.db.profile.gratz.channels[key] = value end,
                        order = 4,
                    },
                    gratzDelayMin = {
                        type = "range",
                        name = L["GRATZ_DELAY_MIN"] or "Delay Min (ms)",
                        desc = L["GRATZ_DELAY_MIN_DESC"] or "The message is sent after a random delay between Min and Max, instead of instantly, so it feels a bit more human. Set both to 0 to send instantly.",
                        min = 0, max = 10000, step = 250,
                        get = function() return self.db.profile.gratz.delayMin end,
                        set = function(_, value)
                            self.db.profile.gratz.delayMin = value
                            if self.db.profile.gratz.delayMax < value then
                                self.db.profile.gratz.delayMax = value
                            end
                        end,
                        order = 5,
                    },
                    gratzDelayMax = {
                        type = "range",
                        name = L["GRATZ_DELAY_MAX"] or "Delay Max (ms)",
                        desc = L["GRATZ_DELAY_MAX_DESC"] or "The upper end of the random delay range described above.",
                        min = 0, max = 10000, step = 250,
                        get = function() return self.db.profile.gratz.delayMax end,
                        set = function(_, value)
                            self.db.profile.gratz.delayMax = value
                            if self.db.profile.gratz.delayMin > value then
                                self.db.profile.gratz.delayMin = value
                            end
                        end,
                        order = 5.1,
                    },
                    gratzGroupingTime = {
                        type = "range",
                        name = L["GRATZ_GROUPING"] or "Minimum Gap Between Messages (ms)",
                        desc = L["GRATZ_GROUPING_DESC"] or "Prevents spam when several achievements/joins happen close together.",
                        min = 0, max = 60000, step = 500,
                        get = function() return self.db.profile.gratz.groupingTime end,
                        set = function(_, value) self.db.profile.gratz.groupingTime = value end,
                        order = 6,
                    },
                    levelUpHeader = {
                        type = "header",
                        name = L["LEVELUP_HEADER"] or "Party/Raid Level Up Gratz",
                        order = 6.1,
                    },
                    levelUpEnable = {
                        type = "toggle",
                        name = L["LEVELUP_ENABLE"] or "Enable Level Up Gratz",
                        desc = L["LEVELUP_ENABLE_DESC"] or "Automatically congratulate party/raid members when they level up (uses the same channels above).",
                        get = function() return self.db.profile.gratz.levelUpEnable end,
                        set = function(_, value) self.db.profile.gratz.levelUpEnable = value end,
                        order = 6.2,
                    },
                    levelUpMessage = {
                        type = "input",
                        name = L["LEVELUP_MESSAGE"] or "Level Up Message",
                        desc = L["LEVELUP_MESSAGE_DESC"] or "The message sent when a party/raid member levels up. Use %s for their name and %d for their new level.",
                        get = function() return self.db.profile.gratz.levelUpMessage end,
                        set = function(_, value) self.db.profile.gratz.levelUpMessage = value end,
                        width = "full",
                        order = 6.3,
                    },
                    guildLevelUpEnable = {
                        type = "toggle",
                        name = L["GUILD_LEVELUP_ENABLE"] or "Also Congratulate the Whole Guild",
                        desc = L["GUILD_LEVELUP_ENABLE_DESC"] or "Extends level up gratz to ANY guild member (not just people in your group) by watching the guild roster for level changes, same as Guild Roster Manager's own level-up log does internally. Off by default - can mean a lot of guild chat traffic in a big guild. Uses the Level Up Message above and the Guild channel toggle.",
                        get = function() return self.db.profile.gratz.guildLevelUpEnable end,
                        set = function(_, value) self.db.profile.gratz.guildLevelUpEnable = value end,
                        order = 6.4,
                    },
                    minLevel = {
                        type = "range",
                        name = L["GRATZ_MINLEVEL"] or "Only Congratulate Above Level",
                        desc = L["GRATZ_MINLEVEL_DESC"] or "Level Up Gratz (party/raid and, if enabled, guild-wide) only fires once the character's NEW level is at least this high. Set to 1 to congratulate every level up.",
                        min = 1, max = 60, step = 1,
                        get = function() return self.db.profile.gratz.minLevel end,
                        set = function(_, value) self.db.profile.gratz.minLevel = value end,
                        order = 6.5,
                    },
                    levelInterval = {
                        type = "range",
                        name = L["GRATZ_LEVEL_INTERVAL"] or "Congratulate Every N Levels",
                        desc = L["GRATZ_LEVEL_INTERVAL_DESC"] or "Only send Level Up Gratz on levels that are a multiple of this (combined with the Min Level above). E.g. 5 with Min Level 15 congratulates at 15, 20, 25, 30... Set to 1 to congratulate every level up.",
                        min = 1, max = 20, step = 1,
                        get = function() return self.db.profile.gratz.levelInterval end,
                        set = function(_, value) self.db.profile.gratz.levelInterval = value end,
                        order = 6.6,
                    },
                    welcomeHeader = {
                        type = "header",
                        name = L["WELCOME_HEADER"] or "Guild Welcome",
                        order = 7,
                    },
                    welcomeEnable = {
                        type = "toggle",
                        name = L["WELCOME_ENABLE"] or "Enable Guild Welcome",
                        desc = L["WELCOME_ENABLE_DESC"] or "Automatically welcome new members when they join the guild (never retroactively for people who joined while you were offline).",
                        get = function() return self.db.profile.guildWelcome.enable end,
                        set = function(_, value) self.db.profile.guildWelcome.enable = value end,
                        order = 8,
                    },
                    welcomeMessage = {
                        type = "input",
                        name = L["WELCOME_MESSAGE"] or "Welcome Message",
                        desc = L["WELCOME_MESSAGE_DESC"] or "The message sent to guild chat when a new member joins.",
                        get = function() return self.db.profile.guildWelcome.message end,
                        set = function(_, value) self.db.profile.guildWelcome.message = value end,
                        width = "full",
                        order = 9,
                    },
                    welcomeDelayMin = {
                        type = "range",
                        name = L["WELCOME_DELAY_MIN"] or "Welcome Delay Min (ms)",
                        desc = L["WELCOME_DELAY_MIN_DESC"] or "The welcome message is sent after a random delay between Min and Max, instead of instantly. Set independently from the Gratz delay above. Set both to 0 to send instantly.",
                        min = 0, max = 30000, step = 500,
                        get = function() return self.db.profile.guildWelcome.delayMin end,
                        set = function(_, value)
                            self.db.profile.guildWelcome.delayMin = value
                            if self.db.profile.guildWelcome.delayMax < value then
                                self.db.profile.guildWelcome.delayMax = value
                            end
                        end,
                        order = 9.5,
                    },
                    welcomeDelayMax = {
                        type = "range",
                        name = L["WELCOME_DELAY_MAX"] or "Welcome Delay Max (ms)",
                        desc = L["WELCOME_DELAY_MAX_DESC"] or "The upper end of the random welcome delay range described above.",
                        min = 0, max = 30000, step = 500,
                        get = function() return self.db.profile.guildWelcome.delayMax end,
                        set = function(_, value)
                            self.db.profile.guildWelcome.delayMax = value
                            if self.db.profile.guildWelcome.delayMin > value then
                                self.db.profile.guildWelcome.delayMin = value
                            end
                        end,
                        order = 9.6,
                    },
                    gratzNote = {
                        type = "description",
                        name = function()
                            local grmStatus = self:IsGRMLoaded()
                                and (L["GRM_DETECTED"] or "Guild Roster Manager detected - no conflicts, we only read the public note, never write it.")
                                or (L["GRM_NOT_DETECTED"] or "Guild Roster Manager not detected.")
                            return (L["GRATZ_NOTE"] or "Tip: anyone can opt themselves out of gratz/welcome guild-wide by putting '[ng]' anywhere in their own public note (Guild Roster right-click > Edit Public Note).") .. "\n" .. grmStatus
                        end,
                        fontSize = "medium",
                        order = 10,
                    },
                },
            },
            profiles = profiles,
            footer = {
                type = "description",
                name = function()
                    -- Fetch dynamic data
                    local addonVersion = self:GetAddonVersion()
                    local addonAuthor = self:GetAddonAuthor()
                    local selectedLocale = DingClassic.db.profile.selectedLocale or "Unknown"
                    local activePool = DingClassic.db.profile.selectedMessagePool or "Default"
                    local isEnabled = DingClassic.db.profile.enable and "|cff00ff00Enabled|r" or "|cffff0000Disabled|r"
            
                    -- Construct the footer text
                    return string.format(
                        "|cffffff00Ding Classic|r |cff00ff00(v%s)|r    " ..
                        "|cffffffffLocale:|r |cff00ff00%s|r    " ..
                        "|cffffffffStatus:|r %s    " ..
                        "|cffffffffActive Pool:|r |cff00ff00%s|r    " ..
                        "|cffffffffAuthor:|r |cff00ff00%s|r",
                        addonVersion,
                        selectedLocale,
                        isEnabled,
                        activePool,
                        addonAuthor
                    )
                end,
                fontSize = "medium",
                order = -1, -- Ensure it appears at the bottom
            },
        },
    }
end

-- Opens the native (canvas) settings panel using Blizzard's own auto-assigned
-- numeric category ID (via :GetID()) - NOT a manually-set string ID, which a
-- recent patch broke for Settings.OpenToCategory even though several addons
-- (and Blizzard's own older example code) still use that now-broken pattern.
-- Falls back to a chat message instead of a Lua error if anything about this
-- still doesn't work on a given client.
function DingClassic:OpenNativeSettings()
    -- Opening the Settings panel is protected in combat on modern clients (the
    -- call is blocked, and pcall can't catch that) - just say so instead.
    if InCombatLockdown and InCombatLockdown() then
        self:Print(self.L and self.L["SETTINGS_IN_COMBAT"] or "Can't open the settings while you're in combat - try again once the fight is over.")
        return
    end
    local ok = false
    if self.nativeCategory and self.nativeCategory.GetID then
        ok = pcall(Settings.OpenToCategory, self.nativeCategory:GetID())
    end
    if not ok then
        self:Print("Couldn't open the settings panel automatically - open it manually via Esc > Options > AddOns > Ding Classic Options.")
    end
end

function DingClassic:RefreshOptions()
    AceConfigRegistry:NotifyChange("DingClassic")
end

-- Widget builders for the canvas-layout native panel. Built from raw
-- CreateFrame + texture file paths rather than named XML templates
-- (e.g. "InterfaceOptionsCheckButtonTemplate"), since this beta client has
-- already been seen to be missing/rename base-UI templates. Every widget
-- writes straight to the caller-supplied get/set - no reliance on Settings'
-- own auto-persistence (that's the part that isn't saving reliably here).
local ROW_HEIGHT = 26

local function AttachTooltip(frame, title, tooltip)
    if not tooltip then return end
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(tooltip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function AddCanvasCheckbox(parent, y, label, tooltip, getFn, setFn)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(22, 22)
    cb:SetPoint("TOPLEFT", 16, y)
    cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    cb:SetChecked(getFn() and true or false)
    cb:SetScript("OnClick", function(self)
        setFn(self:GetChecked() and true or false)
    end)
    local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetText(label)
    AttachTooltip(cb, label, tooltip)
    return y - ROW_HEIGHT
end

-- A simple "current value + click to cycle" button, used instead of a real
-- dropdown menu (avoids depending on UIDropDownMenuTemplate).
-- A real dropdown: click the button to show a small list of options below it,
-- click an option to pick it. Built entirely from plain frames/textures (no
-- UIDropDownMenuTemplate or other named XML template), consistent with the
-- rest of this panel's defensive approach on this beta client.
local openDropdown = nil -- only one popout list open at a time

local function AddCanvasDropdown(parent, y, label, tooltip, options, getFn, setFn)
    local title = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 16, y)
    title:SetText(label)

    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(220, 22)
    btn:SetPoint("TOPLEFT", 260, y + 4)
    btn:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight", "ADD")
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.4)
    local btnText = btn:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    btnText:SetPoint("LEFT", 8, 0)
    btnText:SetPoint("RIGHT", -18, 0)
    btnText:SetJustifyH("LEFT")
    local arrow = btn:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetText("v")

    local popout = CreateFrame("Frame", nil, btn)
    popout:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
    popout:SetSize(220, (#options * 20) + 4)
    popout:SetFrameStrata("TOOLTIP")
    local pbg = popout:CreateTexture(nil, "BACKGROUND")
    pbg:SetAllPoints()
    pbg:SetColorTexture(0.06, 0.06, 0.06, 0.97)
    popout:Hide()

    local function Refresh()
        local current = getFn()
        for _, opt in ipairs(options) do
            if opt.value == current then
                btnText:SetText(opt.text)
                return
            end
        end
        btnText:SetText(tostring(current))
    end

    for i, opt in ipairs(options) do
        local row = CreateFrame("Button", nil, popout)
        row:SetSize(220, 20)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
        row:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight", "ADD")
        local rowText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        rowText:SetPoint("LEFT", 8, 0)
        rowText:SetText(opt.text)
        row:SetScript("OnClick", function()
            setFn(opt.value)
            Refresh()
            popout:Hide()
            openDropdown = nil
        end)
    end

    btn:SetScript("OnClick", function()
        if popout:IsShown() then
            popout:Hide()
            openDropdown = nil
        else
            if openDropdown and openDropdown ~= popout then
                openDropdown:Hide()
            end
            popout:Show()
            openDropdown = popout
        end
    end)
    AttachTooltip(btn, label, tooltip)
    Refresh()
    return y - ROW_HEIGHT
end

local function AddCanvasEditBox(parent, y, label, tooltip, getFn, setFn)
    local title = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 16, y)
    title:SetText(label)

    -- Guaranteed-visible current value, shown as a plain FontString (the
    -- same kind used for checkbox labels elsewhere in this panel, which we
    -- know renders correctly). This client's EditBox widget doesn't seem to
    -- display its own internal text, so we show the value here regardless,
    -- and keep the EditBox below purely for typing a new value.
    local currentValue = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    currentValue:SetPoint("TOPLEFT", 16, y - 20)
    currentValue:SetWidth(360)
    currentValue:SetJustifyH("LEFT")
    local function RefreshCurrentValue()
        currentValue:SetText("|cff888888Current:|r " .. tostring(getFn() or ""))
    end
    RefreshCurrentValue()

    local eb = CreateFrame("EditBox", nil, parent)
    eb:SetSize(360, 22)
    eb:SetPoint("TOPLEFT", 16, y - 40)
    eb:SetAutoFocus(false)

    -- Defensive font setup: try known font objects in order, then fall back
    -- to a raw font file path if none of them are available/valid in this
    -- client (we've already seen other base-UI globals missing this beta).
    local fontOK = false
    for _, fontObj in ipairs({ ChatFontNormal, GameFontHighlight, GameFontNormalSmall, GameFontNormal, NumberFontNormal }) do
        if fontObj and not fontOK then
            fontOK = pcall(eb.SetFontObject, eb, fontObj)
        end
    end
    if not fontOK then
        pcall(eb.SetFont, eb, "Fonts\\FRIZQT__.TTF", 12, "")
        print("|cffff9900[DC EditBox]|r No named font object worked for '" .. label .. "', used raw Fonts\\FRIZQT__.TTF fallback.")
    end

    eb:SetTextColor(1, 1, 1, 1)
    eb:SetTextInsets(4, 4, 0, 0)
    local bg = eb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.3)
    eb:SetText(tostring(getFn() or ""))
    eb:SetScript("OnEnterPressed", function(self)
        setFn(self:GetText())
        RefreshCurrentValue()
        self:ClearFocus()
    end)
    eb:SetScript("OnEditFocusLost", function(self)
        setFn(self:GetText())
        RefreshCurrentValue()
    end)
    AttachTooltip(eb, label, tooltip)
    return y - ROW_HEIGHT - 42
end

local function AddCanvasButton(parent, y, buttonText, tooltip, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(200, 24)
    btn:SetPoint("TOPLEFT", 16, y)
    btn:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight", "ADD")
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.15, 0.12, 0.05, 0.9)
    local border = btn:CreateTexture(nil, "BORDER")
    border:SetColorTexture(1, 0.82, 0, 0.6)
    border:SetPoint("TOPLEFT")
    border:SetPoint("BOTTOMRIGHT")
    local innerBg = btn:CreateTexture(nil, "ARTWORK")
    innerBg:SetPoint("TOPLEFT", 1, -1)
    innerBg:SetPoint("BOTTOMRIGHT", -1, 1)
    innerBg:SetColorTexture(0.15, 0.12, 0.05, 0.9)
    local text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("CENTER")
    text:SetText(buttonText)
    btn:SetScript("OnClick", onClick)
    AttachTooltip(btn, buttonText, tooltip)
    return y - ROW_HEIGHT, btn
end

local function AddCanvasSlider(parent, y, label, tooltip, minValue, maxValue, step, getFn, setFn)
    local title = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 16, y)

    local slider = CreateFrame("Slider", nil, parent)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(200, 16)
    slider:SetPoint("TOPLEFT", 16, y - 22)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(getFn() or minValue)

    local function UpdateLabel(value)
        title:SetText(label .. ": " .. tostring(value))
    end
    UpdateLabel(getFn() or minValue)

    slider:SetScript("OnValueChanged", function(self, value)
        value = math.floor(value + 0.5)
        setFn(value)
        UpdateLabel(value)
    end)
    AttachTooltip(slider, label, tooltip)
    return y - ROW_HEIGHT - 22
end

-- Native (non-Ace3-GUI) options panel for Retail/Forever-style clients using
-- a Blizzard Settings canvas category (same approach as Auctionator), with
-- hand-built widgets that read/write self.db.profile directly ourselves -
-- Settings.RegisterAddOnSetting's own auto-persistence isn't reliably saving
-- in this beta, so we don't depend on it at all.
function DingClassic:RegisterNativeOptions()
    local L = self.L
    local profile = self.db.profile

    local mainFrame = CreateFrame("Frame")
    local category = Settings.RegisterCanvasLayoutCategory(mainFrame, L["TITLE"] or "Ding Classic")

    local generalFrame = CreateFrame("Frame")
    Settings.RegisterCanvasLayoutSubcategory(category, generalFrame, L["TABS_GENERAL"] or "General")

    local optionsFrame = CreateFrame("Frame")
    Settings.RegisterCanvasLayoutSubcategory(category, optionsFrame, L["TABS_OPTIONS"] or "Options")

    local gratzFrame = CreateFrame("Frame")
    Settings.RegisterCanvasLayoutSubcategory(category, gratzFrame, L["TABS_GRATZ"] or "Gratz & Welcome")

    -- Info header (version/status/locale/pool/debug) on the top-level page
    -- (what you see when you click "Ding Classic Options" itself, before
    -- picking a subcategory) - same at-a-glance info the old Ace3 panel
    -- header used to show. Note: WoW addons cannot make network requests,
    -- so an "update available" check against CurseForge isn't possible
    -- from in-game - use the CurseForge app/WoWUp for that.
    do
        local title = mainFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -16)
        title:SetText(L["TITLE"] or "Ding Classic")

        local info = mainFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        info:SetPoint("TOPLEFT", 16, -44)
        info:SetWidth(460)
        info:SetJustifyH("LEFT")
        info:SetSpacing(4)
        local function RefreshInfo()
            local statusText = profile.enable and ("|cff00ff00" .. (L["INFO_ENABLED"] or "Enabled") .. "|r")
                or ("|cffff0000" .. (L["INFO_DISABLED"] or "Disabled") .. "|r")
            local debugText = profile.debugMode and ("|cff00ff00" .. (L["INFO_ON"] or "On") .. "|r")
                or ("|cffaaaaaa" .. (L["INFO_OFF"] or "Off") .. "|r")
            info:SetText(
                (L["INFO_VERSION"] or "Version") .. ": |cffffff00" .. tostring(self.version) .. "|r    "
                .. (L["INFO_STATUS"] or "Status") .. ": " .. statusText .. "    "
                .. (L["INFO_DEBUG"] or "Debug Mode") .. ": " .. debugText .. "\n"
                .. (L["INFO_LOCALE"] or "Locale") .. ": |cffffff00" .. tostring(profile.selectedLocale) .. "|r    "
                .. (L["INFO_POOL"] or "Active Pool") .. ": |cffffff00" .. tostring(profile.selectedMessagePool) .. "|r    "
                .. (L["INFO_PROFILE"] or "Profile") .. ": |cffffff00" .. tostring(self.db:GetCurrentProfile()) .. "|r\n"
                .. (L["INFO_AUTHOR"] or "Author") .. ": |cffffff00" .. tostring(self.author) .. "|r\n\n"
                .. "|cff888888" .. (L["INFO_LATEST"] or "Check CurseForge for the latest version. Source & issues on GitHub:") .. "|r\n"
                .. "|cff3399ffgithub.com/morno/DingClassic|r\n\n"
                .. "|cff888888" .. (L["INFO_SELECT"] or "Select General, Options, or Gratz & Welcome on the left to change settings.") .. "|r"
            )
        end
        RefreshInfo()
        self.RefreshNativeInfoHeader = RefreshInfo
    end

    -- ===== General =====
    local y = -16

    y = AddCanvasCheckbox(generalFrame, y, L["ENABLE"] or "Enable Ding Messages",
        L["ENABLE_DESC"] or "Toggle ding messages on or off.",
        function() return profile.enable end,
        function(v)
            profile.enable = v
            if self.RefreshNativeInfoHeader then self.RefreshNativeInfoHeader() end
        end)

    y = AddCanvasCheckbox(generalFrame, y, L["HIDE_MINIMAP"] or "Hide Minimap Button",
        L["HIDE_MINIMAP_DESC"] or "Toggle the minimap button on or off.",
        function() return profile.minimap.hide end,
        function(v)
            profile.minimap.hide = v
            if LDBIcon then
                if v then LDBIcon:Hide("DingClassic") else LDBIcon:Show("DingClassic") end
            end
        end)

    y = AddCanvasCheckbox(generalFrame, y, L["DEBUG"] or "Enable Debug Mode",
        L["DEBUG_DESC"] or "Prints extra [DEBUG] trace lines to chat when gratz/welcome logic runs, and logs Legacy Challenge events for later review (/dc showlog).",
        function() return profile.debugMode end,
        function(v)
            self:SetDebugMode(v)
            if self.RefreshNativeInfoHeader then self.RefreshNativeInfoHeader() end
            if self.RefreshDebugButtons then self.RefreshDebugButtons() end
        end)

    -- Debug action buttons: only shown while Debug Mode is on. These wrap
    -- the same /dc showlog / clearlog / showallevents / clearallevents
    -- commands, so you don't have to type them.
    do
        local debugFrames = {}
        local dy = y
        local btn
        dy, btn = AddCanvasButton(generalFrame, dy, L["SHOW_LOG"] or "Show Debug Log",
            L["SHOW_LOG_DESC"] or "Print the last 20 debug log entries to chat.",
            function() self:ShowDebugLog() end)
        table.insert(debugFrames, btn)

        dy, btn = AddCanvasButton(generalFrame, dy, L["CLEAR_LOG"] or "Clear Debug Log",
            L["CLEAR_LOG_DESC"] or "Clear the debug log.",
            function() self:ClearDebugLog() end)
        table.insert(debugFrames, btn)

        dy, btn = AddCanvasButton(generalFrame, dy, L["SHOW_ALL_EVENTS"] or "Show All Captured Events",
            L["SHOW_ALL_EVENTS_DESC"] or "Print every distinct game event seen so far (use /dc showallevents <filter> in chat to narrow it down).",
            function() self:ShowAllEvents() end)
        table.insert(debugFrames, btn)

        dy, btn = AddCanvasButton(generalFrame, dy, L["CLEAR_ALL_EVENTS"] or "Clear Captured Events",
            L["CLEAR_ALL_EVENTS_DESC"] or "Clear the list of captured event names.",
            function() self:ClearAllEvents() end)
        table.insert(debugFrames, btn)

        local function RefreshDebugButtons()
            for _, frame in ipairs(debugFrames) do
                if profile.debugMode then frame:Show() else frame:Hide() end
            end
        end
        RefreshDebugButtons()
        self.RefreshDebugButtons = RefreshDebugButtons

        y = dy
    end

    do
        local localeOptions = {}
        for locale, label in pairs(self.availableLocales) do
            table.insert(localeOptions, { value = locale, text = label })
        end
        y = AddCanvasDropdown(generalFrame, y, L["LOCALE_LABEL"] or "Select Locale",
            L["LOCALE_DESC"] or "Choose the language for the addon. Click to cycle, reloads the UI.",
            localeOptions,
            function() return profile.selectedLocale end,
            function(v)
                if v ~= profile.selectedLocale then
                    profile.selectedLocale = v
                    ReloadUI()
                end
            end)
    end

    -- Account-wide by default, with an opt-out per character (mirrors what
    -- AceDB's Profiles tab already offers on Classic-family clients).
    do
        local function DeepCopy(t)
            if type(CopyTable) == "function" then
                local ok, result = pcall(CopyTable, t)
                if ok then return result end
            end
            local copy = {}
            for k, v in pairs(t) do
                copy[k] = (type(v) == "table") and DeepCopy(v) or v
            end
            return copy
        end

        y = AddCanvasCheckbox(generalFrame, y, L["USE_CHAR_PROFILE"] or "Use Character-Specific Settings",
            L["USE_CHAR_PROFILE_DESC"] or "By default all characters on this account share the same settings. Enable this to give the current character its own separate copy instead. Reloads the UI to apply.",
            function()
                local raw = self.db.raw
                return raw and raw.charUsesOwnProfile and raw.charUsesOwnProfile[self.db.charKey] or false
            end,
            function(v)
                local raw = self.db.raw
                local charKey = self.db.charKey
                if type(raw.charUsesOwnProfile) ~= "table" then raw.charUsesOwnProfile = {} end
                if v then
                    -- Starting point for the new character-specific copy: whatever
                    -- this character was just using (the shared profile).
                    if type(raw.charProfiles) ~= "table" then raw.charProfiles = {} end
                    raw.charProfiles[charKey] = DeepCopy(self.db.profile)
                end
                raw.charUsesOwnProfile[charKey] = v
                ReloadUI()
            end)
    end

    -- ===== Options =====
    y = -16
    do
        local poolOptions = {}
        for poolName in pairs(self.messagePools) do
            table.insert(poolOptions, { value = poolName, text = poolName })
        end
        y = AddCanvasDropdown(optionsFrame, y, L["POOL_LABEL"] or "Select Message Pool",
            L["POOL_DESC"] or "Choose a set of messages for level-up announcements.",
            poolOptions,
            function() return profile.selectedMessagePool end,
            function(v)
                profile.selectedMessagePool = v
                if self.RefreshNativeInfoHeader then self.RefreshNativeInfoHeader() end
            end)
    end

    y = AddCanvasDropdown(optionsFrame, y, L["DING_INTERVAL"] or "Ding Interval",
        L["DING_INTERVAL_DESC"] or "Choose how often to send ding messages",
        {
            { value = 1, text = L["DING_INTERVAL_1"] or "Every Level" },
            { value = 5, text = L["DING_INTERVAL_5"] or "Every 5 Levels" },
            { value = 10, text = L["DING_INTERVAL_10"] or "Every 10 Levels" },
        },
        function() return profile.levelInterval end,
        function(v) profile.levelInterval = v end)

    y = AddCanvasCheckbox(optionsFrame, y, L["SEND_DING_PARTY"] or "Send Ding Messages to Party",
        L["SEND_DING_PARTY_DESC"] or "When you level up, send the ding message to your Party chat.",
        function() return profile.channels.party end,
        function(v) profile.channels.party = v end)
    y = AddCanvasCheckbox(optionsFrame, y, L["SEND_DING_GUILD"] or "Send Ding Messages to Guild",
        L["SEND_DING_GUILD_DESC"] or "When you level up, send the ding message to your Guild chat.",
        function() return profile.channels.guild end,
        function(v) profile.channels.guild = v end)
    y = AddCanvasCheckbox(optionsFrame, y, L["SEND_DING_RAID"] or "Send Ding Messages to Raid",
        L["SEND_DING_RAID_DESC"] or "When you level up, send the ding message to your Raid chat.",
        function() return profile.channels.raid end,
        function(v) profile.channels.raid = v end)

    if IsForeverClient() then
        y = AddCanvasDropdown(optionsFrame, y, L["GUILD_MODE_LABEL"] or "How to send guild messages (WoW Forever)",
            L["GUILD_MODE_DESC"] or "WoW Forever only lets addons post in guild chat right after a key press or click.",
            {
                { value = "auto", text = L["GUILD_MODE_AUTO"] or "Next key press / world click" },
                { value = "prefill", text = L["GUILD_MODE_PREFILL"] or "Open chat box, I press Enter" },
                { value = "button", text = L["GUILD_MODE_BUTTON"] or "Only the Ding Classic button" },
            },
            function() return self:GetGuildSendMode() end,
            function(v) self:SetGuildSendMode(v) end)
    end

    y = y - 10
    y = AddCanvasButton(optionsFrame, y, L["TEST"] or "Test Ding Message",
        L["TEST_DESC"] or "Send a random test ding message from the selected pool.",
        function()
            self:SendLevelUpMessage(UnitLevel("player"))
        end)

    -- ===== Gratz & Welcome (ported from AutoGratzer) =====
    -- Achievement settings live in their own container (achBox) that is only
    -- shown on request; everything after it lives in restBox, which moves up
    -- or down depending on whether achBox is visible.
    y = -16
    local achBox = CreateFrame("Frame", nil, gratzFrame)
    local restBox = CreateFrame("Frame", nil, gratzFrame)
    achBox:SetSize(1, 1)
    restBox:SetSize(1, 1)
    local achTop

    local function LayoutAchievementSettings()
        local show = profile.showAchievementGratz and true or false
        achBox:SetShown(show)
        restBox:ClearAllPoints()
        restBox:SetPoint("TOPLEFT", gratzFrame, "TOPLEFT", 0, show and (achTop - achBox.height) or achTop)
    end

    y = AddCanvasCheckbox(gratzFrame, y, L["SHOW_ACHIEVEMENT_GRATZ"] or "Show Achievement Gratz Settings",
        L["SHOW_ACHIEVEMENT_GRATZ_DESC"] or "Achievement gratz only works on game versions that announce achievements in chat (not WoW Forever, Classic Era or TBC Anniversary), so its settings are hidden by default.",
        function() return profile.showAchievementGratz end,
        function(v)
            profile.showAchievementGratz = v
            LayoutAchievementSettings()
        end)

    achTop = y
    achBox:SetPoint("TOPLEFT", gratzFrame, "TOPLEFT", 0, achTop)
    local ay = 0
    ay = AddCanvasCheckbox(achBox, ay, L["GRATZ_ENABLE"] or "Enable Achievement Gratz",
        L["GRATZ_ENABLE_DESC_NATIVE"] or "Automatically congratulate guild/party/raid members when they earn an achievement.",
        function() return profile.gratz.achievementEnable end,
        function(v) profile.gratz.achievementEnable = v end)
    ay = AddCanvasEditBox(achBox, ay, L["GRATZ_MESSAGE"] or "Gratz Message (use %s for name)",
        L["GRATZ_MESSAGE_DESC_NATIVE"] or "Sent when someone earns an achievement.",
        function() return profile.gratz.message end,
        function(v) profile.gratz.message = v end)
    achBox.height = -ay

    -- Everything below is positioned inside restBox, starting at its top.
    y = 0
    y = AddCanvasCheckbox(restBox, y, L["SEND_GRATZ_GUILD"] or "Send Gratz to Guild",
        L["SEND_GRATZ_GUILD_DESC"] or "When a guild member earns an achievement, congratulate them in Guild chat.",
        function() return profile.gratz.channels.guild end,
        function(v) profile.gratz.channels.guild = v end)
    y = AddCanvasCheckbox(restBox, y, L["SEND_GRATZ_PARTY"] or "Send Achievement Gratz to Party",
        L["SEND_GRATZ_PARTY_DESC"] or "When a party member earns an achievement, congratulate them in Party chat.",
        function() return profile.gratz.channels.party end,
        function(v) profile.gratz.channels.party = v end)
    y = AddCanvasCheckbox(restBox, y, L["SEND_GRATZ_RAID"] or "Send Achievement Gratz to Raid",
        L["SEND_GRATZ_RAID_DESC"] or "When a raid member earns an achievement, congratulate them in Raid chat.",
        function() return profile.gratz.channels.raid end,
        function(v) profile.gratz.channels.raid = v end)

    y = AddCanvasCheckbox(restBox, y, L["LEVELUP_ENABLE"] or "Enable Level Up Gratz",
        L["LEVELUP_ENABLE_DESC"] or "Automatically congratulate party/raid members when they level up.",
        function() return profile.gratz.levelUpEnable end,
        function(v) profile.gratz.levelUpEnable = v end)
    y = AddCanvasCheckbox(restBox, y, L["GUILD_LEVELUP_ENABLE"] or "Also Congratulate the Whole Guild",
        L["GUILD_LEVELUP_ENABLE_DESC"] or "Extends level up gratz to any guild member, not just people in your group.",
        function() return profile.gratz.guildLevelUpEnable end,
        function(v) profile.gratz.guildLevelUpEnable = v end)

    y = AddCanvasEditBox(restBox, y, L["LEVELUP_MESSAGE"] or "Level Up Message (%s=name, %d=level)",
        L["LEVELUP_MESSAGE_DESC_NATIVE"] or "Sent when a tracked member levels up.",
        function() return profile.gratz.levelUpMessage end,
        function(v) profile.gratz.levelUpMessage = v end)

    y = AddCanvasSlider(restBox, y, L["GRATZ_MINLEVEL"] or "Only Congratulate Above Level",
        L["GRATZ_MINLEVEL_DESC"] or "Level Up Gratz only fires once the new level is at least this high.",
        1, 60, 1,
        function() return profile.gratz.minLevel end,
        function(v) profile.gratz.minLevel = v end)
    y = AddCanvasSlider(restBox, y, L["GRATZ_LEVEL_INTERVAL"] or "Congratulate Every N Levels",
        L["GRATZ_LEVEL_INTERVAL_DESC"] or "Only send Level Up Gratz on levels that are a multiple of this.",
        1, 20, 1,
        function() return profile.gratz.levelInterval end,
        function(v) profile.gratz.levelInterval = v end)

    y = AddCanvasCheckbox(restBox, y, L["WELCOME_ENABLE"] or "Enable Guild Welcome",
        L["WELCOME_ENABLE_DESC"] or "Automatically welcome new members when they join the guild.",
        function() return profile.guildWelcome.enable end,
        function(v) profile.guildWelcome.enable = v end)

    y = AddCanvasEditBox(restBox, y, L["WELCOME_MESSAGE"] or "Welcome Message (use %s for name)",
        L["WELCOME_MESSAGE_DESC_NATIVE"] or "Sent to guild chat when a new member joins.",
        function() return profile.guildWelcome.message end,
        function(v) profile.guildWelcome.message = v end)

    LayoutAchievementSettings()

    Settings.RegisterAddOnCategory(category)
    self.nativeCategory = category
end

function DingClassic:RegisterOptions()
    if HasNativeSettingsAPI() then
        -- Retail / Forever: use Blizzard's own Settings API, bypass Ace3's GUI entirely.
        self:RegisterNativeOptions()
    else
        -- Classic Era / older clients without the Settings API: keep Ace3.
        local options = self:GetOptions()
        AceConfig:RegisterOptionsTable("DingClassic", options)
        AceConfigDialog:AddToBlizOptions("DingClassic", "DingClassic")
    end
end
