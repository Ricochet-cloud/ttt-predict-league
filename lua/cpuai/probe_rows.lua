-- probe_rows.lua : walk the P1 cursor along a fixed key sequence on the versus select screen and
-- log the hovered character (0x304709) after every press, with a long settle time.
-- TTT_KEYS = sequence of U/D/L/R letters, e.g. "UUDR UDR"; spaces ignored. Exits when done.
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local function fld(p, n) return ports[p].fields[n] end
local K = { U = fld(":JVS_PLAYER1", "P1 Up"), D = fld(":JVS_PLAYER1", "P1 Down"),
            L = fld(":JVS_PLAYER1", "P1 Left"), R = fld(":JVS_PLAYER1", "P1 Right") }
local coin = fld(":JVS_COIN1", "Coin 1")
local s1, s2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")
local keys = {}
for ch in (os.getenv("TTT_KEYS") or ""):gmatch("[UDLR]") do keys[#keys + 1] = ch end
local GAP = tonumber(os.getenv("TTT_GAP") or "50")
local log = io.open(os.getenv("TTT_OUT") or "lua/cpuai/probe_rows.txt", "w")
local fr, start = 0, 1500 + 400
emu.register_frame_done(function()
  fr = fr + 1
  mem:write_u8(0x243C08, 1)
  local a = fr - 1500
  for k = 0, 3 do
    if a == 10 + k * 15 then coin:set_value(1) elseif a == 16 + k * 15 then coin:clear_value() end
  end
  if a == 100 then s1:set_value(1) elseif a == 106 then s1:clear_value() end
  if a == 130 then s2:set_value(1) elseif a == 136 then s2:clear_value() end
  if fr < start then return end
  local i, step = (fr - start) // GAP, (fr - start) % GAP
  if step == 0 then
    local cur = mem:read_u8(0x304709)
    log:write(string.format("%d %s %d\n", i, keys[i] or "-", cur)); log:flush()
    if os.getenv("TTT_SNAP") then manager.machine.video:snapshot() end
    if i >= #keys then log:close(); manager.machine:exit() return end
    K[keys[i + 1]]:set_value(1)
  elseif step == 6 then
    local k = keys[i + 1]; if k then K[k]:clear_value() end
  end
end)

