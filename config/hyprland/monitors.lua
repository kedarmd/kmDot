-- Load display settings overrides (written by kmDot Display module).
-- Falls back to hardcoded defaults if the file doesn't exist or is empty.
local ok, overrides = pcall(require, "display-settings")
if ok and type(overrides) == "table" and #overrides > 0 then
    -- Connected connector names, read once from sysfs (read-only).
    local function connectedOutputs()
        local set = {}
        local ok, p = pcall(io.popen, 'grep -H . /sys/class/drm/card*-*/status 2>/dev/null')
        if not ok or not p then return set end
        for line in p:lines() do
            local name = line:match('card%d+%-([^/]+)/status:connected$')
            if name then set[name] = true end
        end
        p:close()
        return set
    end

    -- Same built-in connector types as the display UI (displaystate.js).
    local function isInternalOutput(name)
        local n = name:lower()
        return n:match('^edp') ~= nil or n:match('^lvds') ~= nil or n:match('^dsi') ~= nil
    end

    -- The display UI persists external-only mode for the next login. If no
    -- enabled external output is physically connected, keep the laptop usable
    -- by enabling its panel for this session. The saved mode is left untouched,
    -- so reconnecting the display restores the chosen layout.
    local internalRule
    local externalConnected = false
    local connected = connectedOutputs()
    for _, rule in ipairs(overrides) do
        if type(rule) == 'table' and type(rule.output) == 'string' then
            if isInternalOutput(rule.output) then
                if rule.disabled == true then internalRule = rule end
            elseif rule.disabled ~= true and connected[rule.output] then
                externalConnected = true
            end
        end
    end
    if internalRule and not externalConnected then
        internalRule.disabled = false
        internalRule.position = '0x0'
    end

    for _, rule in ipairs(overrides) do hl.monitor(rule) end
else
    -- Internal display on the left (at origin 0,0)
    hl.monitor({
        output   = "eDP-1",
        mode     = "1920x1080@60",
        position = "0x0",
        scale    = 1,
    })

    -- External display on the right (offset by 1920 pixels)
    hl.monitor({
        output   = "HDMI-A-1",
        mode     = "1920x1080@120",
        position = "1920x0",
        scale    = 1,
    })
end

