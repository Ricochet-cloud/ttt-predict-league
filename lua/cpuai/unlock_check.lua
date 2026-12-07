-- unlock_check.lua : open the 2P versus select screen, screenshot it, then walk the P1 cursor
-- over the whole grid (Up/Down/Left/Right) and log every character ID it lands on (0x304709).
-- Used to see which hidden characters an nvram save has unlocked. Exits by itself.
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local OUT = os.getenv("TTT_OUT") or "lua/cpuai/unlock_log.txt"
local log = io.open(OUT, "w")
local function L(s) log:write(s .. "\n"); log:flush() end
local function fld(p, n) return ports[p].fields[n] end
local press = {}   -- frame -> list of {field, on}
local function tap(f, field, len)
  press[f] = press[f] or {}; table.insert(press[f], {field, true})
  press[f + (len or 6)] = press[f + (len or 6)] or {}; table.insert(press[f + (len or 6)], {field, false})
end
local coin = fld(":JVS_COIN1", "Coin 1")
for k = 0, 3 do tap(1510 + k * 15, coin) end
tap(1600, fld(":JVS_PLAYER1", "1 Player Start"))
tap(1630, fld(":JVS_PLAYER2", "2 Players Start"))
local seen = {}
local seq, f0 = {}, 1860
-- walk: for each of the starting row, Up x3 then Down x6, moving Right 10 times overall
local dirs = {}
for col = 1, 10 do
  for _ = 1, 3 do table.insert(dirs, "P1 Up") end
  for _ = 1, 6 do table.insert(dirs, "P1 Down") end
  for _ = 1, 3 do table.insert(dirs, "P1 Up") end
  table.insert(dirs, "P1 Right")
end
for i, d in ipairs(dirs) do tap(f0 + i * 16, fld(":JVS_PLAYER1", d)) end
local last = f0 + #dirs * 16 + 60
local fr = 0
emu.register_frame_done(function()
  fr = fr + 1
  mem:write_u8(0x243C08, 1)
  for _, a in ipairs(press[fr] or {}) do
    if a[2] then a[1]:set_value(1) else a[1]:clear_value() end
  end
  if fr == 1840 then manager.machine.video:snapshot(); L("snapshot at select screen") end
  if fr > f0 and (fr - f0) % 16 == 12 then
    local h = mem:read_u8(0x304709)
    local i = (fr - f0 - 12) // 16
    L(string.format("step %d %s -> hover %d", i, dirs[i] or "-", h))
    if not seen[h] then seen[h] = true end
  end
  if fr == last then
    local ids = {}
    for k in pairs(seen) do table.insert(ids, k) end
    table.sort(ids)
    L("distinct hover ids: " .. table.concat(ids, ","))
    manager.machine.video:snapshot()
    log:close(); manager.machine:exit()
  end
end)
