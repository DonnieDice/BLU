-- BLU chat output must carry exactly one BLU prefix, even when a caller embeds its own tag.
local out = {}
_G.print = function(...) out[#out + 1] = table.concat({ ... }, " ") end
_G.CreateFrame = function() return setmetatable({}, { __index = function() return function() end end }) end
local src = assert(io.open("core/core.lua", "r")):read("*a")
local a = assert(src:find("local function StripEmbeddedPrefix", 1, true))
local b = assert(src:find("function BLU:NormalizeDebugScope", 1, true))
local CHAT_PREFIX, CHAT_ERROR_PREFIX = "[BLU]", "[BLU error]"
local BLU = {}
local chunk = assert(loadstring("local BLU, CHAT_PREFIX, CHAT_ERROR_PREFIX = ...\n" .. src:sub(a, b - 1) .. "\nreturn BLU"))
chunk(BLU, CHAT_PREFIX, CHAT_ERROR_PREFIX)
local function check(c, m) if not c then error("CHECK FAILED: " .. m, 2) end end

BLU:Print("|cff00ccffBLU:|r Options cannot be opened in combat. Queued to open after combat.")
check(out[1] == "[BLU] Options cannot be opened in combat. Queued to open after combat.", "embedded colored tag is dropped, got: " .. tostring(out[1]))
BLU:Print("plain message")
check(out[2] == "[BLU] plain message", "plain messages are untouched")
BLU:Print("BLU: tagged without colour")
check(out[3] == "[BLU] tagged without colour", "plain 'BLU:' tag is dropped")
BLU:Print("|cff00ccffBLU:|r first |cff00ccffBLU:|r second")
check(out[4] == "[BLU] first |cff00ccffBLU:|r second", "only the leading tag is removed")
BLU:PrintError("|cff00ccffBLU:|r bad thing")
check(out[5] == "[BLU error] bad thing", "errors get the same treatment")

-- Output must follow a chat window the player can actually see. A client with several chat
-- windows can leave DEFAULT_CHAT_FRAME (ChatFrame1) hidden, and then every line vanishes.
local function fakeChatFrame(shown)
    local frame = { messages = {}, shown = shown }
    function frame:IsShown() return self.shown end
    function frame:AddMessage(text) self.messages[#self.messages + 1] = text end
    return frame
end
local hiddenDefault, visibleWindow = fakeChatFrame(false), fakeChatFrame(true)
_G.ChatFrame1, _G.ChatFrame4 = hiddenDefault, visibleWindow
_G.DEFAULT_CHAT_FRAME = hiddenDefault
_G.NUM_CHAT_WINDOWS = 4
local sinkBLU = {}
assert(loadstring("local BLU, CHAT_PREFIX, CHAT_ERROR_PREFIX = ...\n" .. src:sub(a, b - 1) .. "\nreturn BLU"))(
    sinkBLU, CHAT_PREFIX, CHAT_ERROR_PREFIX)
sinkBLU:Print("visible please")
check(visibleWindow.messages[1] == "[BLU] visible please",
    "output goes to the shown chat window, got: " .. tostring(visibleWindow.messages[1]))
check(#hiddenDefault.messages == 0, "a hidden default frame does not swallow the line")
visibleWindow.shown, hiddenDefault.shown = false, true
sinkBLU:Print("default again")
check(hiddenDefault.messages[1] == "[BLU] default again",
    "a shown default frame is preferred over later windows")
_G.ChatFrame1, _G.ChatFrame4, _G.DEFAULT_CHAT_FRAME, _G.NUM_CHAT_WINDOWS = nil, nil, nil, nil

print = nil
io.write("chat-prefix-test OK\n")
