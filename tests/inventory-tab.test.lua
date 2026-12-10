-- The Inventory test tab: explicit count/aggregate statuses, no unknown-as-zero,
-- and OnChanged subscription acquired on show and released on hide.
local function check(cond, msg) if not cond then error("CHECK FAILED: " .. msg, 2) end end
local file = assert(io.open("data/visualtest.lua"))
local source = file:read("*a")
file:close()
local a = assert(source:find("local function BuildInventoryTab", 1, true))
local b = assert(source:find("-- Register every test tab", a, true))
local code = source:sub(a, b - 1) .. "\nreturn BuildInventoryTab"

local function widget(opts)
    return {
        opts = opts,
        text = opts and opts.text or "",
        SetText = function(self, text) self.text = text end,
        GetText = function(self) return self.text end,
    }
end

local function boot(inventory)
    local placed = {}
    local UI = {
        CreateLabel = function(_, _, opts) return widget(opts) end,
        CreateTextInput = function(_, _, opts) return widget(opts) end,
        CreateSwitch = function(_, _, opts) return widget(opts) end,
        CreateButton = function(_, _, opts) return widget(opts) end,
    }
    local R = {
        GetUI = function() return UI end,
        GetInventory = function() return inventory end,
    }
    local frame = { scripts = {} }
    function frame:HookScript(name, fn) self.scripts[name] = fn end
    local env = setmetatable({
        R = R,
        Place = function()
            return function(w) placed[#placed + 1] = w; return w end
        end,
    }, { __index = _G })
    local chunk = assert(loadstring(code))
    setfenv(chunk, env)
    local BuildInventoryTab = chunk()
    return frame, placed, BuildInventoryTab
end

-- 1. Older framework without the module degrades clearly.
local frame, placed, build = boot(nil)
build(frame)
check(#placed == 2 and placed[2].text:find("no inventory module", 1, true),
    "a missing inventory module is explained, not hidden")
check(next(frame.scripts) == nil, "no subscription is attempted without the module")

-- 2. Normal lifecycle.
local subscribed, unsubscribed = 0, 0
local Inventory = {
    GetItemCount = function(_, id, bank, reagent)
        if id == 2589 then return 7 end
        return nil, "unavailable"
    end,
    GetRemainingMaterials = function()
        return { { onHandCount = 7, requiredCount = 6, stillNeeded = 0, countKnown = true } }
    end,
    OnChanged = function()
        subscribed = subscribed + 1
        return function() unsubscribed = unsubscribed + 1 end
    end,
}
frame, placed, build = boot(Inventory)
build(frame)
frame.scripts.OnShow()
check(subscribed == 1, "the first show subscribes once")
frame.scripts.OnShow()
check(subscribed == 1, "repeated shows do not duplicate the subscription")
frame.scripts.OnHide()
check(unsubscribed == 1, "hide releases the subscription")
frame.scripts.OnShow()
check(subscribed == 2 and unsubscribed == 1, "reopening creates exactly one new subscription")

local countLabel, aggregateLabel, eventLabel = placed[6], placed[7], placed[8]
check(countLabel.text:find("GetItemCount(2589", 1, true) and countLabel.text:find("7", 1, true),
    "the live count is displayed")
check(aggregateLabel.text:find("onHand=7", 1, true) and aggregateLabel.text:find("required=6", 1, true),
    "the merged-material arithmetic is displayed")
check(eventLabel.text:find("notifications this session: 0", 1, true),
    "the notification counter starts at zero")

-- 3. Unknown counts are shown as unknown, never as zero inventory.
Inventory.GetItemCount = function() return nil, "unavailable" end
frame.scripts.OnShow()
check(countLabel.text:find("unknown", 1, true), "unknown evidence is displayed as unknown")
check(not countLabel.text:find(": 0", 1, true), "unknown is not rendered as a zero count")

print("INVENTORY TAB OK (degrade, lifecycle, count/aggregate statuses, unknown handling)")
