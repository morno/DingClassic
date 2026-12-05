-- Ensure LibStub and AceLocale are available
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
if not AceLocale then
    error("AceLocale-3.0 is not loaded. Ensure all dependencies are properly included.")
end

-- Ensure global namespace is initialized
_G.DINGCLASSIC = _G.DINGCLASSIC or {}

local L = AceLocale:NewLocale("DingClassic", "enUS", true)
if L then
L["LOCALES"] = {
    enUS = "English",
}

L["TITLE"] = "Ding Classic Options"
L["ENABLE"] = "Enable Ding Messages"
L["ENABLE_DESC"] = "Toggle ding messages on or off."
L["DISABLED_WARNING"] = "Ding Classic is currently disabled. Please enable it to send messages."
L["HIDE_MINIMAP"] = "Hide Minimap Button"
L["HIDE_MINIMAP_DESC"] = "Toggle the minimap button on or off."
L["TEST"] = "Test Ding Message"
L["TEST_DESC"] = "Send a random test ding message from the selected pool."
L["CHANNELS"] = "Channels"
L["CHANNELS_NOTE"] = "Note: on WoW Forever, guild messages need a key press or click to send (see /dc guildmode). Party and raid send automatically."
L["CHANNELS_DESC"] = "Select the channels to send the message to."
L["GUILD"] = "Guild"
L["RAID"] = "Raid"
L["PARTY"] = "Party"

-- Native (Blizzard Settings API) panel labels - distinct from the short
-- PARTY/GUILD/RAID keys above (which are shared with the Ace3 "Channels"
-- multiselect and the achievement-gratz multiselect, and are too ambiguous
-- to reuse standalone).
L["SEND_DING_PARTY"] = "Send Ding Messages to Party"
L["SEND_DING_PARTY_DESC"] = "When you level up, send the ding message to your Party chat (only has an effect while you're in a party)."
L["SEND_DING_GUILD"] = "Send Ding Messages to Guild"
L["SEND_DING_GUILD_DESC"] = "When you level up, send the ding message to your Guild chat."
L["SEND_DING_RAID"] = "Send Ding Messages to Raid"
L["SEND_DING_RAID_DESC"] = "When you level up, send the ding message to your Raid chat (only has an effect while you're in a raid group)."
L["SEND_GRATZ_GUILD"] = "Send Gratz to Guild"
L["SEND_GRATZ_GUILD_DESC"] = "Send gratz (level ups, and achievements where available) about guild members to Guild chat."
L["SEND_GRATZ_PARTY"] = "Send Gratz to Party"
L["SEND_GRATZ_PARTY_DESC"] = "Send gratz about party members to Party chat (instance chat in dungeon finder groups)."
L["SEND_GRATZ_RAID"] = "Send Gratz to Raid"
L["SEND_GRATZ_RAID_DESC"] = "Send gratz about raid members to Raid chat (instance chat in battleground/LFR raids)."

-- Native panel: options page, guild send mode (WoW Forever), achievement toggle
L["DING_INTERVAL"] = "Ding Interval"
L["DING_INTERVAL_DESC"] = "Choose how often to send ding messages."
L["DING_INTERVAL_1"] = "Every Level"
L["DING_INTERVAL_5"] = "Every 5 Levels"
L["DING_INTERVAL_10"] = "Every 10 Levels"
L["GUILD_MODE_LABEL"] = "How to send guild messages (WoW Forever)"
L["GUILD_MODE_DESC"] = "WoW Forever only lets addons post in guild chat right after a key press or click."
L["GUILD_MODE_AUTO"] = "Next key press / world click"
L["GUILD_MODE_PREFILL"] = "Open chat box, I press Enter"
L["GUILD_MODE_BUTTON"] = "Only the Ding Classic button"
L["GUILD_MODE_POPUP"] = "Ding Classic\n\nWoW Forever only lets addons post in guild chat right after a key press or click. How should Ding Classic send its guild messages?\n\n|cffffd100Key / click|r: sent with your next key press or click in the game world (recommended).\n|cffffd100Enter|r: the chat box opens with the text, you press Enter.\n|cffffd100Button|r: only when you click the Ding Classic button.\n\nYou can change this later with /dc guildmode."
L["GUILD_MODE_BTN_AUTO"] = "Key / click"
L["GUILD_MODE_BTN_PREFILL"] = "Enter"
L["GUILD_MODE_BTN_BUTTON"] = "Button"
L["GUILD_MODE_SET"] = "Guild messages will be sent with: %s. Change any time with /dc guildmode or in the settings."
L["GUILD_MODE_SET_AUTO"] = "next key press or click in the game world"
L["GUILD_MODE_SET_PREFILL"] = "press Enter in the chat box"
L["GUILD_MODE_SET_BUTTON"] = "the Ding Classic button / /dc post only"
L["PENDING_NOTICE"] = "This game version only allows %s chat from a key press or click. %s: %s  (Change with /dc guildmode.)"
L["PENDING_HOW_AUTO"] = "Your next key press or click in the game world sends it (or click the Ding Classic button / type /dc post)"
L["PENDING_HOW_PREFILL"] = "The chat box opens with the text - press Enter to send it"
L["PENDING_HOW_BUTTON"] = "Click the Ding Classic button (or type /dc post) to send it"
L["SETTINGS_IN_COMBAT"] = "Can't open the settings while you're in combat - try again once the fight is over."
L["SHOW_ACHIEVEMENT_GRATZ"] = "Show Achievement Gratz Settings"
L["SHOW_ACHIEVEMENT_GRATZ_DESC"] = "Achievement gratz only works on game versions that announce achievements in chat (not WoW Forever, Classic Era or TBC Anniversary), so its settings are hidden by default."
L["GRATZ_MESSAGE_DESC_NATIVE"] = "Sent when someone earns an achievement. Use %s for their name."
L["LEVELUP_MESSAGE_DESC_NATIVE"] = "Sent when a tracked member levels up."
L["WELCOME_MESSAGE_DESC_NATIVE"] = "Sent to guild chat when a new member joins."
L["INFO_VERSION"] = "Version"
L["INFO_STATUS"] = "Status"
L["INFO_DEBUG"] = "Debug Mode"
L["INFO_LOCALE"] = "Locale"
L["INFO_POOL"] = "Active Pool"
L["INFO_PROFILE"] = "Profile"
L["INFO_AUTHOR"] = "Author"
L["INFO_ENABLED"] = "Enabled"
L["INFO_DISABLED"] = "Disabled"
L["INFO_ON"] = "On"
L["INFO_OFF"] = "Off"
L["INFO_LATEST"] = "Check CurseForge for the latest version. Source & issues on GitHub:"
L["INFO_SELECT"] = "Select General, Options, or Gratz & Welcome on the left to change settings."
L["GRATZ_ENABLE_DESC_NATIVE"] = "Automatically congratulate guild/party/raid members when they earn an achievement. Note: WoW Forever uses a 'Legacy' system instead of traditional Achievements - this may not trigger there yet. Run /dc sniffevents to help us find the right event."
L["POOL_LABEL"] = "Select Message Pool:"
L["POOL_DESC"] = "Choose a set of messages for level-up announcements."
L["LOCALE_LABEL"] = "Select Locale:"
L["LOCALE_DESC"] = "Choose the language for the addon. Reloading the UI maybe is required to apply changes."
L["PREVIEW_SECTION"] = "Message Preview"
L["PREVIEW_SECTION_DESC"] = "Preview random messages from the selected pool."
L["REFRESH_PREV"] = "Refresh Preview"
L["REFRESH_PREV_DESC"] = "Refresh the displayed messages from the current pool."
L["NO_MESSAGES"] = "No messages available in the selected pool."

-- Tab Names
L["TABS_GENERAL"] = "General"
L["TABS_GENERAL_DESC"] = "General Settings"
L["TABS_OPTIONS"] = "Options"
L["TABS_OPTIONS_DESC"] = "Options Settings"
L["TABS_GRATZ"] = "Gratz & Welcome"
L["TABS_GRATZ_DESC"] = "Achievement congratulations and guild welcome messages."

-- Gratz & Welcome tab (ported from AutoGratzer)
L["GRATZ_HEADER"] = "Achievement Gratz"
L["GRATZ_ENABLE"] = "Enable Achievement Gratz"
L["GRATZ_ENABLE_DESC"] = "Automatically congratulate guild/party/raid members when they earn an achievement."
L["GRATZ_MESSAGE"] = "Gratz Message"
L["GRATZ_MESSAGE_DESC"] = "The message sent when someone earns an achievement. Use %s to include their name."
L["GRATZ_CHANNELS"] = "Gratz Channels"
L["GRATZ_CHANNELS_DESC"] = "Select which channels get achievement gratz."
L["GRATZ_DELAY_MIN"] = "Delay Min (ms)"
L["GRATZ_DELAY_MIN_DESC"] = "The message is sent after a random delay between Min and Max, instead of instantly, so it feels a bit more human. Set both to 0 to send instantly."
L["GRATZ_DELAY_MAX"] = "Delay Max (ms)"
L["GRATZ_DELAY_MAX_DESC"] = "The upper end of the random delay range described above."
L["GRATZ_GROUPING"] = "Minimum Gap Between Messages (ms)"
L["GRATZ_GROUPING_DESC"] = "Prevents spam when several achievements/joins happen close together."
L["LEVELUP_HEADER"] = "Party/Raid Level Up Gratz"
L["LEVELUP_ENABLE"] = "Enable Level Up Gratz"
L["LEVELUP_ENABLE_DESC"] = "Automatically congratulate party/raid members when they level up (uses the same channels above)."
L["LEVELUP_MESSAGE"] = "Level Up Message"
L["LEVELUP_MESSAGE_DESC"] = "The message sent when a party/raid member levels up. Use %s for their name and %d for their new level."
L["GUILD_LEVELUP_ENABLE"] = "Also Congratulate the Whole Guild"
L["GUILD_LEVELUP_ENABLE_DESC"] = "Extends level up gratz to ANY guild member (not just people in your group) by watching the guild roster for level changes, same as Guild Roster Manager's own level-up log does internally. Off by default - can mean a lot of guild chat traffic in a big guild. Uses the Level Up Message above and the Guild channel toggle."
L["GRATZ_MINLEVEL"] = "Only Congratulate Above Level"
L["GRATZ_MINLEVEL_DESC"] = "Level Up Gratz (party/raid and, if enabled, guild-wide) only fires once the character's NEW level is at least this high. Set to 1 to congratulate every level up."
L["GRATZ_LEVEL_INTERVAL"] = "Congratulate Every N Levels"
L["GRATZ_LEVEL_INTERVAL_DESC"] = "Only send Level Up Gratz on levels that are a multiple of this (combined with the Min Level above). E.g. 5 with Min Level 15 congratulates at 15, 20, 25, 30... Set to 1 to congratulate every level up."
L["WELCOME_HEADER"] = "Guild Welcome"
L["WELCOME_ENABLE"] = "Enable Guild Welcome"
L["WELCOME_ENABLE_DESC"] = "Automatically welcome new members when they join the guild (never retroactively for people who joined while you were offline)."
L["WELCOME_MESSAGE"] = "Welcome Message"
L["WELCOME_MESSAGE_DESC"] = "The message sent to guild chat when a new member joins. Use %s to include their name."
L["WELCOME_DELAY_MIN"] = "Welcome Delay Min (ms)"
L["WELCOME_DELAY_MIN_DESC"] = "The welcome message is sent after a random delay between Min and Max, instead of instantly. Set independently from the Gratz delay above. Set both to 0 to send instantly."
L["WELCOME_DELAY_MAX"] = "Welcome Delay Max (ms)"
L["WELCOME_DELAY_MAX_DESC"] = "The upper end of the random welcome delay range described above."
L["GRATZ_NOTE"] = "Tip: anyone can opt themselves out of gratz/welcome guild-wide by putting '[ng]' anywhere in their own public note (Guild Roster right-click > Edit Public Note)."
L["GRM_DETECTED"] = "Guild Roster Manager detected - no conflicts, we only read the public note, never write it."
L["GRM_NOT_DETECTED"] = "Guild Roster Manager not detected."

-- Debug messages
L["DEBUG"] = "Enable Debug Mode"
L["DEBUG_DESC"] = "Enable or disable debug output"

-- Debug panel buttons (native Settings panel, shown only when Debug Mode is on)
L["SHOW_LOG"] = "Show Debug Log"
L["SHOW_LOG_DESC"] = "Print the last 20 debug log entries to chat."
L["CLEAR_LOG"] = "Clear Debug Log"
L["CLEAR_LOG_DESC"] = "Clear the debug log."
L["SHOW_ALL_EVENTS"] = "Show All Captured Events"
L["SHOW_ALL_EVENTS_DESC"] = "Print every distinct game event seen so far (use /dc showallevents <filter> in chat to narrow it down)."
L["CLEAR_ALL_EVENTS"] = "Clear Captured Events"
L["CLEAR_ALL_EVENTS_DESC"] = "Clear the list of captured event names."

-- Per-character settings override (native Settings panel)
L["USE_CHAR_PROFILE"] = "Use Character-Specific Settings"
L["USE_CHAR_PROFILE_DESC"] = "By default all characters on this account share the same settings. Enable this to give the current character its own separate copy instead. Reloads the UI to apply."

-- Message pools
L["MESSAGE_Default"] = {
    "Ding! Level %d! My character's leveling is so epic, even dragons ask for tips on breathing fire.",
    "Ding! Level %d! My character has gained more levels than I've had hot dinners.",
    "Ding! Level %d! I've leveled up so much, I'm considering opening a 'Level Up' consultancy.",
    "Ding! Level %d! My character is so legendary, they put 'Legend of Zelda' to shame.",
    "Ding! Level %d! My character's leveling speed is faster than a caffeinated squirrel on a double espresso.",
    "Ding! Level %d! My character is now so powerful, they don't defeat bosses, bosses defeat themself out of fear.",
    "Ding! Level %d! I've leveled up so much, even Gandalf asked for leveling advice.",
    "Ding! Level %d! My character is so maxed out, they can high-five Thor without flinching.",
    "Ding! Level %d! My character is so overpowered, they can sneeze and defeat an entire army.",
    "Ding! Level %d! My character's leveling speed is faster than my WiFi... most of the time.",
    "Ding! Level %d! My character is so strong, they can open a pickle jar on the first try.",
    "Ding! Level %d! I've leveled up so many times, my character has a Ph.D. in Dingology.",
    "Ding! Level %d! I'm not addicted, I'm just passionately committed to my character's success.",
    "Ding! Level %d! My character is now eligible for the 'Most Leveled' award at the MMO Oscars.",
    "Ding! Level %d! My character is so fast at leveling, they give The Flash a run for his money.",
    "Ding! Level %d! I've leveled up so much, even the loading screen tips ask me for advice.",
    "Ding! Level %d! My character is so good, they leveled up while I was writing this message.",
    "Ding! Level %d! My character now has a better credit score than I do.",
    "Ding! Level %d! I've leveled up so much, I'm considering a second life as a professional leveler.",
    "Ding! Level %d! My character is so maxed out, they're on the cover of Leveler's Weekly.",
    "Ding! Level %d! My character has more XP than all the coffee I've ever consumed.",
    "Ding! Level %d! My character is now legally allowed to carry an oversized weapon.",
    "Ding! Level %d! I've spent more time in Azeroth than I have in reality.",
    "Ding! Level %d! My character is so legendary, they put Chuck Norris out of a job.",
    "Ding! Level %d! I've leveled up more times than I've changed my profile picture.",
    "Ding! Level %d! My character is so overpowered, even Chuck Norris asks for tips.",
    "Ding! Level %d! My character is so epic, they can even butter toast perfectly.",
    "Ding! Level %d! My character is now old enough to vote in Azeroth.",
    "Ding! Level %d! I've spent more time leveling than I have at family gatherings.",
    "Ding! Level %d! My character's Tinder profile just got a lot more impressive.",
    "Ding! Level %d! My character is so fit from all this leveling, even the NPCs are mirin'.",
    "Ding! Level %d! I've achieved the level of procrastination master.",
    "Ding! Level %d! I've probably defeated more dragons than all medieval knights combined.",
    "Ding! Level %d! If only I could level up my cooking skills as fast as my character.",
    "Ding! Level %d! My character is leveling faster than my plants are growing.",
    "Ding! Level %d! I'm so good at this game, I should put it on my resume.",
    "Ding! Level %d! My character is more maxed out than my credit cards.",
    "Ding! Level %d! Now I can finally tell my parents I've achieved something in life.",
    "Ding! Level %d! My social life may be in ruins, but at least my character is thriving!",
    "Ding! Level %d! I swear I'll go outside... after just one more level.",
    "Ding! Level %d! My parents said I'd never amount to anything. Look at me now, Mom!",
    "Ding! Level %d! Who needs sleep when there are epic loot and quests to conquer?",
    "Ding! Level %d! I'd like to thank my coffee maker for keeping me awake on this journey.",
    "Ding! Level %d! My character is leveling up faster than my bank account is depleting.",
    "Ding! Level %d! I may not have a real job, but I'm %d level in a fantasy world!",
    "Ding! Level %d! I've reached the level where I can procrastinate even more effectively.",
    "Ding! Level %d! I'm not addicted; I just have an intense dedication to my virtual self.",
    "Ding! Level %d! My character is now officially better at life than I am.",
    "Ding! Level %d! I'd like to thank my pizza delivery guy for sustaining me through this journey.",
    "Ding! Level %d! I may not have a real diploma, but I have a %d character!",
    "Ding! Level %d! If only I could level up my real-life responsibilities as easily.",
    "Ding! Level %d! Who needs a gym when you can level up from the comfort of your chair?",
    "Ding! Level %d! I told my boss I'm 'leveling up' my skills while working from home.",
    "Ding! Level %d! At this point, I think my character deserves a virtual Ph.D.",
    "Ding! Level %d! I've spent more time in Azeroth than I have in my own hometown.",
    "Ding! Level %d! My character is so legendary, even NPCs ask for autographs.",
    "Ding! Level %d! I've reached the level where I can procrastinate professionally.",
    "Ding! Level %d! My character's leveling speed could break the space-time continuum.",
    "Ding! Level %d! My character is so buffed, even Hercules asked for workout tips.",
    "Ding! Level %d! I've spent more time leveling than I have sleeping... and that's saying something.",
}

L["MESSAGE_HardCore"] = {
    "Ding! Level %d! I've ascended to a new tier of gaming greatness.",
    "Ding! Level %d! I don't always level up, but when I do, it's hardcore.",
    "Ding! Level %d! I eat mobs for breakfast, and leveling up for dessert.",
    "Ding! Level %d! My keyboard fears me and my leveling prowess.",
    "Ding! Level %d! I measure success in levels, and I'm a level millionaire now.",
    "Ding! Level %d! I level up so fast, the game developers send me thank you cards.",
    "Ding! Level %d! I'd say I'm addicted, but that's an understatement.",
    "Ding! Level %d! My character is a max-level beast with legendary gear.",
    "Ding! Level %d! If leveling up was an Olympic sport, I'd be a gold medalist.",
    "Ding! Level %d! My character is the stuff of legends, literally.",
    "Ding! Level %d! I've leveled up so much, even the NPCs ask for my autograph.",
    "Ding! Level %d! I've conquered more dungeons than I have life responsibilities.",
    "Ding! Level %d! I'm the hero Azeroth deserves, and the one it needs right now.",
    "Ding! Level %d! My character is maxed out, and so is my dedication.",
    "Ding! Level %d! My character has leveled up more times than I've said 'for the Horde!'",
    "Ding! Level %d! My character is so hardcore, even Deathwing gives me a high-five.",
    "Ding! Level %d! I've grinded more mobs than I can count.",
    "Ding! Level %d! I've seen things. Terrible, terrible things in Azeroth.",
    "Ding! Level %d! My character is so maxed out, even Khadgar asks for advice.",
    "Ding! Level %d! My character is max level, and my life is max Azeroth.",
    "Ding! Level %d! I've leveled up so much, I should get an honorary degree in leveling.",
    "Ding! Level %d! My character is the living embodiment of 'No life, only leveling.'",
    "Ding! Level %d! I've spent more time in dungeons than I have in daylight.",
    "Ding! Level %d! My character is so hardcore, they punch Deathwing in the face.",
    "Ding! Level %d! My character has achieved levels beyond mortal comprehension.",
    "Ding! Level %d! I've leveled up so much, my character has a fan club.",
    "Ding! Level %d! My character is so legendary, even Illidan takes notes.",
    "Ding! Level %d! I've leveled up more times than I've had hot meals.",
    "Ding! Level %d! My character is max level, max gear, max awesome.",
    "Ding! Level %d! My character is so buffed, even the Lich King is impressed.",
    "Ding! Level %d! My character is so hardcore, they PvP with their eyes closed.",
    "Ding! Level %d! My character is max level, and I'm max addicted.",
    "Ding! Level %d! I've leveled up so much, even the Old Gods fear me.",
    "Ding! Level %d! My character is so epic, they solo raids for fun.",
    "Ding! Level %d! My character is so hardcore, they dual-wield legendary weapons.",
    "Ding! Level %d! My character has leveled up more times than I've blinked.",
    "Ding! Level %d! I've grinded so hard, my coffee machine is my best friend.",
    "Ding! Level %d! My character is so maxed out, they have their own theme music.",
    "Ding! Level %d! My character is so legendary, even Sargeras is taking notes.",
    "Ding! Level %d! My character is max level, max stats, max dedication.",
    "Ding! Level %d! My character is so hardcore, even Ragnaros calls me 'The Firelord'.",
    "Ding! Level %d! My character has leveled up so much, I should get an achievement for it.",
    "Ding! Level %d! My character is max level, and I'm max in-game hours.",
    "Ding! Level %d! My character is so epic, they defeated the Loading Screen Boss.",
    "Ding! Level %d! My character is so hardcore, they level up while sleeping.",
    "Ding! Level %d! My character is max level, and I've maxed out my keyboard.",
    "Ding! Level %d! My character is so legendary, even Arthas calls for my aid.",
    "Ding! Level %d! My character is so maxed out, even Khadgar asks for selfies.",
    "Ding! Level %d! My character is so hardcore, even Deathwing runs away.",
    "Ding! Level %d! My character is max level, and I've maxed out my social life.",
    "Ding! Level %d! My character is so legendary, they have their own holiday in Azeroth.",
    "Ding! Level %d! My character is so hardcore, they don't level up, levels level them.",
    "Ding! Level %d! My character is max level, and my life is max dungeons.",
    "Ding! Level %d! My character is so epic, they solo raid bosses with one hand.",
    "Ding! Level %d! My character is so hardcore, they have a 'Noob Slayer' title.",
    "Ding! Level %d! My character is max level, max gear, and max raiding.",
    "Ding! Level %d! My character is so legendary, they have a legendary cereal named after them.",
    "Ding! Level %d! My character is so hardcore, they PvP blindfolded and still win.",
    "Ding! Level %d! My character is max level, and my real-life XP is lacking.",
    "Ding! Level %d! My character is so legendary, even Thrall asks for advice.",
}

L["MESSAGE_Funny"] = {
    "Ding! Level %d! My character now qualifies for the 'Azeroth's Next Top Model' competition.",
    "Ding! Level %d! I've leveled up so much, I think I now have a PhD in 'Clicking Random Buttons'.",
    "Ding! Level %d! I've leveled up more times than I've blinked today.",
    "Ding! Level %d! My character is now so legendary, they autograph other player's gear.",
    "Ding! Level %d! I've spent more time leveling than I have at family gatherings... oops!",
    "Ding! Level %d! My character's leveling speed is faster than my Wi-Fi... on a good day.",
    "Ding! Level %d! I'm not addicted, I'm just committed to maxing out my character's awesomeness.",
    "Ding! Level %d! My character is now so epic, they defeat bosses in a rock-paper-scissors game.",
    "Ding! Level %d! I've leveled up so much, even the NPCs call me 'boss'.",
    "Ding! Level %d! My character is now maxed out in levels and bad jokes.",
    "Ding! Level %d! My character is now so good, even the game developers ask for tips.",
    "Ding! Level %d! My character is leveling up faster than my pet cat chasing a laser.",
    "Ding! Level %d! My character is so legendary, they've been nominated for 'Character of the Year'.",
    "Ding! Level %d! My character's leveling speed is faster than a mage trying to conjure snacks.",
    "Ding! Level %d! My character has leveled up so much, they're considering retirement in Dalaran.",
    "Ding! Level %d! My character is now so buffed, even the NPCs ask for workout tips.",
    "Ding! Level %d! I've leveled up more times than I've seen the sun this week.",
    "Ding! Level %d! My character is now so epic, they have their own fan club in Stormwind.",
    "Ding! Level %d! My character is leveling up faster than I can find matching socks.",
    "Ding! Level %d! My character is so powerful, they defeat monsters with a stern look.",
    "Ding! Level %d! My character's leveling speed is faster than a murloc running from a raid group.",
    "Ding! Level %d! My character is now so legendary, they have a constellation named after them.",
    "Ding! Level %d! My character has gained more levels than I've had cups of coffee today.",
    "Ding! Level %d! My character is so maxed out, they can solo a raid while doing the Macarena.",
    "Ding! Level %d! My character is now so epic, even the Lich King wants their autograph.",
    "Ding! Level %d! My character's leveling speed is faster than a mage teleporting to Ironforge.",
    "Ding! Level %d! My character is so good, even the Loading Screen Tips are impressed.",
    "Ding! Level %d! My character has leveled up so much, they're considering starting a 'Levelers Anonymous' group.",
    "Ding! Level %d! My character is so legendary, they have a theme song composed in their honor.",
    "Ding! Level %d! My character's leveling speed is faster than a rogue pickpocketing in a crowded Stormwind.",
    "Ding! Level %d! My character is so buffed, they could flex the Exodar into orbit.",
    "Ding! Level %d! My character has more levels than a multi-story gnome engineering project.",
    "Ding! Level %d! My character's leveling speed is faster than a druid shifting forms.",
    "Ding! Level %d! My character is now so epic, even the NPCs roll out the red carpet.",
    "Ding! Level %d! My character's leveling speed is faster than a warlock summoning a demon.",
    "Ding! Level %d! My character is so legendary, even Illidan is taking notes.",
    "Ding! Level %d! My character is now so maxed out, they can solo a raid with a blindfold on.",
    "Ding! Level %d! My character has gained more levels than I have gold... and that's saying something.",
    "Ding! Level %d! My character is so good, even the bosses need a strategy guide to beat them.",
    "Ding! Level %d! My character's leveling speed is faster than a mage portal network.",
    "Ding! Level %d! My character is so legendary, they've been offered a spot in the 'Epic Hall of Fame'.",
    "Ding! Level %d! My character has more levels than a tower of stacked gnomes.",
    "Ding! Level %d! My character is so buffed, they can do push-ups with an ogre on their back.",
    "Ding! Level %d! My character is now so epic, they have their own theme music when they walk.",
    "Ding! Level %d! My character's leveling speed is faster than a gnome with a rocket pack.",
    "Ding! Level %d! My character is so legendary, even Ragnaros is jealous of their fiery attitude.",
    "Ding! Level %d! My character is now max level, max coolness, and max procrastination.",
    "Ding! Level %d! My character is so good, they've been asked to write a 'Leveling for Dummies' book.",
    "Ding! Level %d! My character's leveling speed is faster than a paladin charging into battle.",
    "Ding! Level %d! My character is so legendary, even the Titans ask for advice.",
    "Ding! Level %d! My character is now so buffed, they can lift Mjolnir with one finger.",
    "Ding! Level %d! My character has gained more levels than I've had epic drops.",
    "Ding! Level %d! My character is so good, even Deathwing bowed down in respect.",
    "Ding! Level %d! My character's leveling speed is faster than a rogue pickpocketing at a trade fair.",
    "Ding! Level %d! My character is so legendary, they have a fan club in Darnassus.",
    "Ding! Level %d! My character has gained more levels than I've had Mage conjured pastries.",
    "Ding! Level %d! My character is now so maxed out, they can bench press Orgrimmar.",
    "Ding! Level %d! My character is so good, even the bosses beg for mercy.",
    "Ding! Level %d! My character's leveling speed is faster than a gnome tinkering with explosives.",
    "Ding! Level %d! My character is now so legendary, even the loading screen admires them.",
}

L["MESSAGE_Lore"] = {
    "Ding! Level %d! Just like Thrall, I've risen from the ashes to face the challenges of Azeroth!",
    "Ding! Level %d! I'm channeling my inner Arthas as I march towards max level and beyond.",
    "Ding! Level %d! Like Jaina, I'll stand proud and strong as I progress through Azeroth's trials.",
    "Ding! Level %d! My journey echoes the lore of Illidan Stormrage, embracing power and sacrifice.",
    "Ding! Level %d! I feel the spirit of Uther the Lightbringer guiding me on this path of leveling.",
    "Ding! Level %d! Just like Sylvanas, I'm making my mark in this world, one level at a time.",
    "Ding! Level %d! Much like Malfurion Stormrage, I'm attuned to the natural flow of leveling.",
    "Ding! Level %d! My leveling journey mirrors the rise of the noble Cairne Bloodhoof.",
    "Ding! Level %d! My determination rivals that of Grom Hellscream, charging into the levels ahead.",
    "Ding! Level %d! As a true disciple of the Light, I'm leveling up with the grace of Turalyon.",
    "Ding! Level %d! Like the defiant Varian Wrynn, I stand steadfast in my leveling journey.",
    "Ding! Level %d! My determination matches that of Maiev Shadowsong as I progress in levels.",
    "Ding! Level %d! Much like Khadgar, I seek knowledge and power in the form of leveling up.",
    "Ding! Level %d! My leveling path is reminiscent of the heroic deeds of Anduin Lothar.",
    "Ding! Level %d! Embracing the fire within, I level up with the spirit of Ragnaros.",
    "Ding! Level %d! My leveling journey is a saga worthy of the high chieftain Vol'jin.",
    "Ding! Level %d! Just like the cunning Gul'dan, I'm mastering the levels through intellect and strategy.",
    "Ding! Level %d! I feel the pulse of the Emerald Dream as I level up, much like Ysera.",
    "Ding! Level %d! My leveling journey is a reflection of the fierce warrior Saurfang the Younger.",
    "Ding! Level %d! My leveling path is as legendary as the ancient dragon, Alexstrasza.",
    "Ding! Level %d! I channel the spirit of Jaina Proudmoore as I navigate the levels of Azeroth.",
    "Ding! Level %d! My leveling journey echoes the wisdom of the Prophet Velen.",
    "Ding! Level %d! Just like the legendary Deathwing, I'm causing tremors in the leveling world.",
    "Ding! Level %d! My journey through Azeroth's levels mirrors the vengeance of Akama.",
    "Ding! Level %d! Like Cenarius, I guide my path through leveling with nature's grace.",
    "Ding! Level %d! My leveling adventure is as daring as the deeds of Tirion Fordring.",
    "Ding! Level %d! My leveling journey is a reflection of the resilience of Genn Greymane.",
    "Ding! Level %d! My determination is akin to the bravery of Varok Saurfang.",
    "Ding! Level %d! Like the wise Chen Stormstout, I'm leveling up with jovial determination.",
    "Ding! Level %d! My path through the levels is as iconic as the legendary Medivh.",
    "Ding! Level %d! My leveling journey is a tribute to the legacy of Archmage Antonidas.",
    "Ding! Level %d! My leveling adventure is as enigmatic as the whispers of N'Zoth.",
    "Ding! Level %d! My leveling path mirrors the strategic prowess of Khadgar.",
    "Ding! Level %d! My journey echoes the resilience of the Earthen Ring.",
    "Ding! Level %d! I level up with the wisdom of the mighty Archimonde.",
    "Ding! Level %d! My leveling adventure is a testament to the grit of the Warchief.",
    "Ding! Level %d! I channel the essence of the Dragon Aspects in my leveling journey.",
    "Ding! Level %d! My leveling journey is as fierce as the determination of Grommash Hellscream.",
    "Ding! Level %d! My leveling path is akin to the strength of Cairne Bloodhoof.",
    "Ding! Level %d! Like the legendary Aegwynn, I wield the arcane to level up.",
    "Ding! Level %d! My journey mirrors the might of the ancient Thunderaan, Prince of Air.",
    "Ding! Level %d! My leveling adventure is as legendary as the story of the Ashbringer.",
    "Ding! Level %d! I'm leveling up with the tenacity of the mighty Thoradin.",
    "Ding! Level %d! My path through the levels echoes the lore of the Scarlet Crusade.",
    "Ding! Level %d! My leveling journey is as bold as the tale of The Dark Portal.",
    "Ding! Level %d! I channel the wisdom of the ancients, much like Fandral Staghelm.",
    "Ding! Level %d! Like the resilient Kalecgos, I rise and conquer the levels.",
    "Ding! Level %d! My leveling journey is a tribute to the honor of the Kaldorei.",
    "Ding! Level %d! My leveling adventure mirrors the strength of the mighty Turalyon.",
    "Ding! Level %d! My path through the levels is as noble as the story of Aegwynn.",
    "Ding! Level %d! Like the cunning Blackhand, I dominate the leveling world.",
    "Ding! Level %d! I'm leveling up with the zeal of the Scarlet Crusade.",
    "Ding! Level %d! My leveling journey echoes the legendary tales of the Titans.",
    "Ding! Level %d! My adventure is as mysterious as the whispers of the Old Gods.",
    "Ding! Level %d! My leveling path is as bold as the mighty Khaz'goroth.",
    "Ding! Level %d! My journey is akin to the tales of the legendary Lo'Gosh.",
    "Ding! Level %d! My leveling adventure mirrors the legendary tales of the Titans.",
    "Ding! Level %d! My path through the levels is as enigmatic as the history of Elune.",
    "Ding! Level %d! I'm leveling up with the resilience of the legendary Gnomeregan.",
    "Ding! Level %d! My leveling journey is as legendary as the ancient Tirisfal Glades.",
}
end

-- Assign localization table to global namespace
_G.DINGCLASSIC.L = AceLocale:GetLocale("DingClassic", true)
if not _G.DINGCLASSIC.L then
    error("Localization for DingClassic not loaded. Check AceLocale configuration.")
end