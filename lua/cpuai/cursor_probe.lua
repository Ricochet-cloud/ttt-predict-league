-- cursor_probe.lua: on the 2P versus select screen, move cursors in known steps and dump RAM after each step.
-- P1: A(start) -> B(Right) -> C(Right) -> D(Down)      P2: A -> B(Left) -> C(Left) -> D(stay)
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local function fld(p, n) return ports[p].fields[n] end
local coin1 = fld(":JVS_COIN1", "Coin 1")
local s1, s2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")
local R1, D1 = fld(":JVS_PLAYER1", "P1 Right"), fld(":JVS_PLAYER1", "P1 Down")
local L2 = fld(":JVS_PLAYER2", "P2 Left")
local sched, active = {}, {}
local function at(f, field) sched[#sched + 1] = { f, field } end
local T = 1500
for i = 0, 3 do at(T + 10 + 20 * i, coin1) end
at(T + 100, s1); at(T + 130, s2)
at(T + 360, R1); at(T + 360, L2)
at(T + 420, R1); at(T + 420, L2)
at(T + 480, D1)
local dumps = { [T + 340] = "A", [T + 400] = "B", [T + 460] = "C", [T + 520] = "D" }
local frame = 0
emu.register_frame_done(function()
  frame = frame + 1
  mem:write_u8(0x243C08, 1)
  for f, n in pairs(active) do if n <= 0 then f:clear_value(); active[f] = nil else active[f] = n - 1 end end
  for _, s in ipairs(sched) do if s[1] == frame then s[2]:set_value(1); active[s[2]] = 4 end end
  local tag = dumps[frame]
  if tag then
    local f = io.open("lua/cpuai/force/cursor_" .. tag .. ".bin", "wb"); f:write(mem:read_range(0x200000, 0x3FFFFF, 8)); f:close()
    manager.machine.video:snapshot()
    if tag == "D" then manager.machine:exit() end
  end
end)
