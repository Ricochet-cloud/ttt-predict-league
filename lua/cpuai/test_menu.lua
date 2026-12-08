-- test_menu.lua : enter the service (test) menu and press a key sequence, snapshot after each key.
-- TTT_KEYS letters: T = Service Mode (JVS_SYSTEM), U/D/L/R = P1 stick, A/B = P1 button 1/2, S = 1P start
-- TTT_GAP frames between keys (default 40). First key at frame TTT_FIRST (default 600).
local ports = manager.machine.ioport.ports
local function fld(p, n) return ports[p].fields[n] end
local K = { T = fld(":JVS_SYSTEM", "Service Mode"), U = fld(":JVS_PLAYER1", "P1 Up"), D = fld(":JVS_PLAYER1", "P1 Down"),
  L = fld(":JVS_PLAYER1", "P1 Left"), R = fld(":JVS_PLAYER1", "P1 Right"), A = fld(":JVS_PLAYER1", "P1 Button 1"),
  B = fld(":JVS_PLAYER1", "P1 Button 2"), S = fld(":JVS_PLAYER1", "1 Player Start") }
local keys = {}
for ch in (os.getenv("TTT_KEYS") or "T"):gmatch("[TUDLRABS]") do keys[#keys + 1] = ch end
local GAP, FIRST = tonumber(os.getenv("TTT_GAP") or "40"), tonumber(os.getenv("TTT_FIRST") or "600")
local fr = 0
emu.register_frame_done(function()
  fr = fr + 1
  if fr < FIRST then return end
  local i, step = (fr - FIRST) // GAP, (fr - FIRST) % GAP
  if step == 0 then
    if i > 0 then manager.machine.video:snapshot() end
    if i >= #keys then manager.machine:exit() return end
    K[keys[i + 1]]:set_value(1)
  elseif step == 8 then
    K[keys[i + 1]]:clear_value()
  end
end)
