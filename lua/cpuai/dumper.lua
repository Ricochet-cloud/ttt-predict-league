-- dumper.lua: dump full main RAM during attract demo (CPU vs CPU) and during a real game (no input)
-- MODE env TTT_MODE = "1P" (default) or "2P"
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local MODE = os.getenv("TTT_MODE") or "1P"
local DIR = os.getenv("TTT_DIR") or "lua/cpuai/dumps/"
local out = io.open(DIR .. "log_" .. MODE .. ".txt", "w")
local function log(s) out:write(s .. "\n"); out:flush(); print(s) end

local RAM_START, RAM_END = 0x000000, 0x3FFFFF

local function dump(label)
  local f = io.open(DIR .. MODE .. "_" .. label .. ".bin", "wb")
  if mem.read_range then
    f:write(mem:read_range(RAM_START, RAM_END, 8))
  else
    local t = {}
    for a = RAM_START, RAM_END do
      t[#t + 1] = string.char(mem:read_u8(a))
      if #t == 65536 then f:write(table.concat(t)); t = {} end
    end
    f:write(table.concat(t))
  end
  f:close()
  log("DUMP " .. label)
end

local function fld(p, n) return ports[p] and ports[p].fields[n] end
local coin1 = fld(":JVS_COIN1", "Coin 1")
local start1 = fld(":JVS_PLAYER1", "1 Player Start")
local start2 = fld(":JVS_PLAYER2", "2 Players Start")
local b1 = fld(":JVS_PLAYER1", "P1 Button 1")
local b2 = fld(":JVS_PLAYER2", "P2 Button 1")

local held = {}
local function press(f, n) if f then f:set_value(1); held[f] = n end end
local function tick()
  for f, n in pairs(held) do
    if n <= 0 then f:clear_value(); held[f] = nil else held[f] = n - 1 end
  end
end

local frame, phase = 0, "demo"
local demo_fight_start, game_fight_start, coin_frame = nil, nil, nil
local last_timer, timer_run = 0, 0

emu.register_frame_done(function()
  frame = frame + 1
  tick()
  local p1 = mem:read_u32(0x3540B8) / 65536
  local p2 = mem:read_u32(0x3540BC) / 65536
  local timer = mem:read_u16(0x2434E0)
  if timer ~= last_timer and timer > 0 then timer_run = timer_run + 1 else timer_run = 0 end
  last_timer = timer
  local fighting = p1 > 0 and p2 > 0 and timer_run > 5

  if os.getenv("TTT_SNAP") and frame % 240 == 0 then manager.machine.video:snapshot() end
  if frame % 60 == 0 then
    log(string.format("f=%d phase=%s p1=%.2f p2=%.2f timer=%d", frame, phase, p1, p2, timer))
  end

  if phase == "demo" and os.getenv("TTT_NODEMO") and frame == 1500 then phase = "coin"; coin_frame = frame end
  if phase == "demo" then
    if fighting and not demo_fight_start then demo_fight_start = frame; log("demo fight at " .. frame) end
    if demo_fight_start then
      local d = frame - demo_fight_start
      if d == 60 then dump("demo_a") elseif d == 300 then dump("demo_b") elseif d == 600 then dump("demo_c")
      elseif d == 700 then phase = "coin"; coin_frame = frame end
    end
  elseif phase == "coin" then
    local d = frame - coin_frame
    -- 2 coins = 1 credit on this board; 2P needs 4 coins
    if d == 10 or d == 30 or (MODE == "2P" and (d == 50 or d == 70)) then press(coin1, 5) end
    if d == 120 and MODE ~= "P2" then press(start1, 5) end
    if MODE == "P2" and d == 120 then press(start2, 5) end
    if MODE == "2P" and d == 160 then press(start2, 5) end
    if d > 200 and d % 40 == 0 then if MODE ~= "P2" then press(b1, 3) end; if MODE ~= "1P" then press(b2, 3) end end
    if d > 300 and fighting then phase = "game"; game_fight_start = frame; log("game fight at " .. frame) end
    if d > 6000 then log("FAILED to reach game fight"); manager.machine:exit() end
  elseif phase == "game" then
    local d = frame - game_fight_start
    if d == 60 then dump("game_a") elseif d == 300 then dump("game_b") elseif d == 600 then dump("game_c")
    elseif d == 620 then log("DONE"); manager.machine:exit() end
  end
end)
log("dumper loaded mode=" .. MODE)


