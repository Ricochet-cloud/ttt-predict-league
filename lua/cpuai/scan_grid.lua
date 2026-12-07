-- scan_grid.lua: walk P1's select cursor (Right x11, Up, Right x11, Up, Right x11) and log the hovered ID (0x35401C)
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local function fld(p, n) return ports[p].fields[n] end
local out = io.open("lua/cpuai/force/scan_grid.txt", "w")
local coin1 = fld(":JVS_COIN1", "Coin 1")
local s1, s2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")
local R, U = fld(":JVS_PLAYER1", "P1 Right"), fld(":JVS_PLAYER1", "P1 Up")
local sched, active, reads = {}, {}, {}
local function at(f, field) sched[#sched + 1] = { f, field } end
local T = 1500
for i = 0, 3 do at(T + 10 + 20 * i, coin1) end
at(T + 100, s1); at(T + 130, s2)
local t = T + 360
reads[t - 2] = "start"
for blk = 1, 3 do
  for i = 1, 11 do at(t, R); t = t + 14; reads[t - 2] = "R" .. i end
  if blk < 3 then at(t, U); t = t + 14; reads[t - 2] = "UP" end
end
local frame = 0
emu.register_frame_done(function()
  frame = frame + 1
  mem:write_u8(0x243C08, 1)
  for f, n in pairs(active) do if n <= 0 then f:clear_value(); active[f] = nil else active[f] = n - 1 end end
  for _, s in ipairs(sched) do if s[1] == frame then s[2]:set_value(1); active[s[2]] = 4 end end
  if reads[frame] then
    out:write(string.format("%s hover=%d p2hover=%d\n", reads[frame], mem:read_u8(0x35401C), mem:read_u8(0x35402A))); out:flush()
  end
  if frame == t + 30 then manager.machine.video:snapshot(); manager.machine:exit() end
end)
