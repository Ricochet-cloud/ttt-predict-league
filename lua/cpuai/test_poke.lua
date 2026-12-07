-- test_poke.lua: start a 1P game (P1 human, idle), freeze candidate bytes, and check if P1 starts fighting.
-- TTT_POKE = "243566=1,243608=1"   TTT_MODE = label for output files
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local LABEL = os.getenv("TTT_MODE") or "poke"
local DIR = os.getenv("TTT_DIR") or "lua/cpuai/poke/"
local out = io.open(DIR .. "log_" .. LABEL .. ".txt", "w")
local function log(s) out:write(s .. "\n"); out:flush(); print(s) end

local pokes = {}
for a, v in string.gmatch(os.getenv("TTT_POKE") or "", "(%x+)=(%x+)") do
  pokes[#pokes + 1] = { tonumber(a, 16), tonumber(v, 16) }
end
local WHEN = os.getenv("TTT_WHEN") or "fight"   -- "fight": poke from fight start; "coin": from coin insert

local function fld(p, n) return ports[p] and ports[p].fields[n] end
local coin1, start1 = fld(":JVS_COIN1", "Coin 1"), fld(":JVS_PLAYER1", "1 Player Start")
local b1 = fld(":JVS_PLAYER1", "P1 Button 1")
local held = {}
local function press(f, n) if f then f:set_value(1); held[f] = n end end
local function tick() for f, n in pairs(held) do if n <= 0 then f:clear_value(); held[f] = nil else held[f] = n - 1 end end end

local frame, phase, coin_frame, fight_frame = 0, "boot", nil, nil
local last_timer, run = 0, 0
local p2_start, p1_start
local poking = false

emu.register_frame_done(function()
  frame = frame + 1
  tick()
  if poking then for _, p in ipairs(pokes) do mem:write_u8(p[1], p[2]) end end
  local p1 = mem:read_u32(0x3540B8) / 65536
  local p2 = mem:read_u32(0x3540BC) / 65536
  local timer = mem:read_u16(0x2434E0)
  if timer ~= last_timer and timer > 0 then run = run + 1 else run = 0 end
  last_timer = timer
  local fighting = p1 > 0 and p2 > 0 and run > 5

  if os.getenv("TTT_SNAP") and frame % 300 == 0 then manager.machine.video:snapshot() end
  if frame % 120 == 0 then log(string.format("f=%d %s p1=%.2f p2=%.2f t=%d", frame, phase, p1, p2, timer)) end

  if phase == "boot" and frame == 1500 then phase = "coin"; coin_frame = frame; if WHEN == "coin" then poking = true end end
  if phase == "coin" then
    local d = frame - coin_frame
    if d == 10 or d == 30 then press(coin1, 5) end
    if d == 120 then press(start1, 5) end
    if d > 200 and d % 40 == 0 then press(b1, 3) end
    if d > 300 and fighting then
      phase = "fight"; fight_frame = frame; poking = true
      p1_start, p2_start = p1, p2
      log(string.format("fight at %d p1=%.2f p2=%.2f", frame, p1, p2))
    end
    if d > 6000 then log("RESULT FAIL no fight"); manager.machine:exit() end
  elseif phase == "fight" then
    local d = frame - fight_frame
    if d == tonumber(os.getenv("TTT_LEN") or "1200") or p1 == 0 or p2 == 0 then
      local dealt = p2_start - p2
      log(string.format("RESULT poke=%s p1_lost=%.2f p2_lost=%.2f -> %s", os.getenv("TTT_POKE") or "",
        p1_start - p1, dealt, dealt > 0 and "P1_ATTACKS" or "P1_IDLE"))
      manager.machine:exit()
    end
  end
end)
log("test_poke loaded " .. LABEL)
