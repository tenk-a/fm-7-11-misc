-- coco3.lua: MAME autoboot script, runs the scenario named by $SCEN (see coco3.sh)
local steps = {}
for line in io.lines(os.getenv("SCEN")) do
    line = line:gsub("\r", "")
    if line ~= "" and line:sub(1, 1) ~= "#" then
        steps[#steps + 1] = line
    end
end
local out = os.getenv("OUT") or "."
local i = 1
local due = 0
local function now() return manager.machine.time:as_double() end
s_sub = emu.add_machine_frame_notifier(function()
    if now() < due then
        return
    end
    while i <= #steps do
        local s = steps[i]
        i = i + 1
        local cmd, arg = s:match("^(%S+)%s?(.*)$")
        if cmd == "sleep" then
            due = now() + tonumber(arg)
            return
        elseif cmd == "type" then
            manager.machine.natkeyboard:post(arg .. "\n")
            due = now() + 0.2 + #arg * 0.12
            return
        elseif cmd == "keys" then
            manager.machine.natkeyboard:post_coded(arg)
            due = now() + 0.5
            return
        elseif cmd == "shot" then
            manager.machine.screens[":screen"]:snapshot(arg .. ".png")
        elseif cmd == "host" then
            os.execute("cd '" .. out .. "' && " .. arg)
        end
    end
    manager.machine:exit()
end)
