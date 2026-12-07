-- select_probe.lua: 2P versus, random cursor moves on select screen, CPU flag held.
-- Snapshots every 30 frames from start press until fight, dump 0x200000-0x3FFFFF at fight start, then exit.
-- env: TTT_SEED, TTT_MODE(label), TTT_DIR
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local LABEL = os.getenv("TTT_MODE") or "s"
local DIR = os.getenv("TTT_DIR") or "lua/cpuai/sel/"
local out = io.open(DIR .. "log_" .. LABEL .. ".txt", "w")
local function log(s) out:write(s .. "\n"); out:flush() end
math.randomseed(tonumber(os.getenv("TTT_SEED") or "1"))

local function fld(p, n) return ports[p].fields[n] end
local P = {
  { b = fld(":JVS_PLAYER1", "P1 Button 1"), L = fld(":JVS_PLAYER1", "P1 Left"), R = fld(":JVS_PLAYER1", "P1 Right"),
    U = fld(":JVS_PLAYER1", "P1 Up"), D = fld(":JVS_PLAYER1", "P1 Down") },
  { b = fld(":JVS_PLAYER2", "P2 Button 1"), L = fld(":JVS_PLAYER2", "P2 Left"), R = fld(":JVS_PLAYER2", "P2 Right"),
    U = fld(":JVS_PLAYER2", "P2 Up"), D = fld(":JVS_PLAYER2", "P2 Down") },
}
local coin1 = fld(":JVS_COIN1", "Coin 1")
local start1, start2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")

-- scheduled presses: list of {frame, field, len}
local sched = {}
local function at(f, field, len) sched[#sched + 1] = { f, field, len or 4 } end
local active = {}

local START = 1500
at(START + 10, coin1); at(START + 30, coin1); at(START + 50, coin1); at(START + 70, coin1)
at(START + 100, start1); at(START + 130, start2)
local SEL = START + tonumber(os.getenv("TTT_SELWAIT") or "400")
local plan = {}
for side = 1, 2 do
  local t = SEL
  for pick = 1, 2 do
    local moves = {}
    local h = math.random(-5, 5); local v = math.random(0, 2)
    for _ = 1, math.abs(h) do moves[#moves + 1] = h > 0 and "R" or "L" end
    for _ = 1, v do moves[#moves + 1] = "D" end
    for _, m in ipairs(moves) do at(t, P[side][m], 4); t = t + 12 end
    at(t, P[side].b, 4); t = t + 60
    plan[#plan + 1] = string.format("side%d pick%d h=%d v=%d", side, pick, h, v)
  end
end
log("plan: " .. table.concat(plan, "; "))

local frame, last_timer, run, fight = 0, 0, 0, nil
emu.register_frame_done(function()
  frame = frame + 1
  mem:write_u8(0x243C08, 1)
  for f, n in pairs(active) do if n <= 0 then f:clear_value(); active[f] = nil else active[f] = n - 1 end end
  for _, s in ipairs(sched) do if s[1] == frame then s[2]:set_value(1); active[s[2]] = s[3] end end

  local p1, p2 = mem:read_u32(0x3540B8) / 65536, mem:read_u32(0x3540BC) / 65536
  local timer = mem:read_u16(0x2434E0)
  if timer ~= last_timer and timer > 0 then run = run + 1 else run = 0 end
  last_timer = timer

  if frame > START + 100 and not fight and frame % 30 == 0 then manager.machine.video:snapshot() end
  if frame > START + 300 and not fight and p1 > 0 and p2 > 0 and run > 5 then
    fight = frame
    log("fight at " .. frame)
    local f = io.open(DIR .. LABEL .. "_fight.bin", "wb"); f:write(mem:read_range(0x200000, 0x3FFFFF, 8)); f:close()
    manager.machine.video:snapshot()
  end
  if fight and frame == fight + 60 then
    local f = io.open(DIR .. LABEL .. "_fight60.bin", "wb"); f:write(mem:read_range(0x200000, 0x3FFFFF, 8)); f:close()
    log("DONE"); manager.machine:exit()
  end
  if frame > START + 6000 then log("FAIL"); manager.machine:exit() end
end)
