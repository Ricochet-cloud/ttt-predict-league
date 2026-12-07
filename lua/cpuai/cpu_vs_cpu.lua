-- cpu_vs_cpu.lua : both sides controlled by the game's own CPU AI (MAME 0.289, tektagtuc1)
-- Key: 0x243C08 (u8) = 1 makes P1 CPU-controlled (cheat DB "Select Player Type"; 1 in attract demo, 0 in real play).
--      Must be held from before the round starts (poking mid-round only takes effect next round).
-- Credits: 2 coins = 1 credit. We start a 1P game (P2 is CPU anyway), so the result is CPU vs CPU.
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local OUT = os.getenv("TTT_OUT") or "lua/cpuai/cpu_vs_cpu_log.txt"
local out = io.open(OUT, "w")
local function log(s) out:write(s .. "\n"); out:flush(); print(s) end

local CPU_FLAG = 0x243C08
local P1_HP, P2_HP, TIMER = 0x3540B8, 0x3540BC, 0x2434E0

local function fld(p, n) return ports[p] and ports[p].fields[n] end
local coin1, start1 = fld(":JVS_COIN1", "Coin 1"), fld(":JVS_PLAYER1", "1 Player Start")
local b1 = fld(":JVS_PLAYER1", "P1 Button 1")
local start2, b2 = fld(":JVS_PLAYER2", "2 Players Start"), fld(":JVS_PLAYER2", "P2 Button 1")
local VS = os.getenv("TTT_VS") == "1"
local held = {}
local function press(f, n) if f then f:set_value(1); held[f] = n end end
local function tick() for f, n in pairs(held) do if n <= 0 then f:clear_value(); held[f] = nil else held[f] = n - 1 end end end

local frame, last_timer, run, idle = 0, 0, 0, 0
local in_round, rounds, p1_ko_wins, p2_ko_wins = false, 0, 0, 0

emu.register_frame_done(function()
  frame = frame + 1
  tick()
  mem:write_u8(CPU_FLAG, 1)

  local p1 = mem:read_u32(P1_HP) / 65536
  local p2 = mem:read_u32(P2_HP) / 65536
  local timer = mem:read_u16(TIMER)
  if timer ~= last_timer and timer > 0 then run = run + 1 else run = 0 end
  last_timer = timer
  local fighting = p1 > 0 and p2 > 0 and run > 5

  if fighting then
    idle = 0
    if not in_round then in_round = true; log(string.format("[%d] round start", frame)) end
  else
    idle = idle + 1
  end

  -- round end by KO
  if in_round and (p1 == 0 or p2 == 0) then
    in_round = false; rounds = rounds + 1
    local w = (p1 == 0) and "P2" or "P1"
    if w == "P1" then p1_ko_wins = p1_ko_wins + 1 else p2_ko_wins = p2_ko_wins + 1 end
    log(string.format("[%d] round %d KO -> %s (p1=%.2f p2=%.2f)  total P1:%d P2:%d",
      frame, rounds, w, p1, p2, p1_ko_wins, p2_ko_wins))
    if os.getenv("TTT_SNAP") then manager.machine.video:snapshot() end
  end
  -- round end by time-out (timer stopped while both alive)
  if in_round and run == 0 and idle > 120 then
    in_round = false; rounds = rounds + 1
    local w = (p1 > p2) and "P1" or ((p2 > p1) and "P2" or "DRAW")
    log(string.format("[%d] round %d TIME -> %s (p1=%.2f p2=%.2f)", frame, rounds, w, p1, p2))
  end

  -- when nothing is fighting for a while: insert coins / start / confirm selections
  if idle > 300 then
    local k = idle % 240
    if VS then
      -- 2P versus: 4 coins (2 credits), both starts, both confirm
      if k == 0 or k == 15 or k == 30 or k == 45 then press(coin1, 5) end
      if k == 70 then press(start1, 5) end
      if k == 90 then press(start2, 5) end
      if k == 120 or k == 160 or k == 200 then press(b1, 3); press(b2, 3) end
    else
      if k == 0 or k == 20 then press(coin1, 5) end
      if k == 60 then press(start1, 5) end
      if k == 120 or k == 160 or k == 200 then press(b1, 3) end
    end
  end

  if os.getenv("TTT_SNAPALL") and frame % 600 == 0 then manager.machine.video:snapshot() end
  if frame % 3600 == 0 then log(string.format("[%d] alive rounds=%d", frame, rounds)) end
end)
log("cpu_vs_cpu loaded")
