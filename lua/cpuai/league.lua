-- league.lua : random-team CPU vs CPU league loop (MAME 0.289, tektagtuc1, 2P versus mode)
--   0x243C08 = 1      -> game's own CPU AI controls both sides (held every frame, from before coin-in)
--   0x2434D0/D2 (u16) -> P1 team (lead, partner) character IDs; 0x2434D4/D6 -> P2 team
--   0x243C28 / 0x243C2C (u8) -> P1 / P2 round wins in the current match
--   0x2434E0 (u16)    -> round timer (counts down from 4260 while fighting)
-- One match per cycle: coin x4, both starts, random cursor picks, fight until a side reaches WIN rounds,
-- write result, soft reset, repeat.
-- env: TTT_SEED, TTT_OUT (log), TTT_CSV (results csv), TTT_WIN (rounds to win, default 2),
--      TTT_MATCHES (stop after N matches), TTT_SNAP=1 (snapshot at each round end)
-- MAME re-runs the autoboot script after soft_reset while the old callback keeps running: load once only.
if _G.TTT_LEAGUE_LOADED then return end
_G.TTT_LEAGUE_LOADED = true
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local OUT = os.getenv("TTT_OUT") or "lua/cpuai/league_log.txt"
local CSV = os.getenv("TTT_CSV") or "lua/cpuai/league_results.csv"
local WIN = tonumber(os.getenv("TTT_WIN") or "2")
local MAXM = tonumber(os.getenv("TTT_MATCHES") or "0")
local out = io.open(OUT, "a")
local function log(s) out:write(os.date("%Y-%m-%d %H:%M:%S ") .. s .. "\n"); out:flush(); print(s) end
local newcsv = io.open(CSV, "r") == nil
local csv = io.open(CSV, "a")
if newcsv then csv:write("time,match,p1_lead,p1_partner,p2_lead,p2_partner,winner,p1_rounds,p2_rounds,frames\n") end
math.randomseed(tonumber(os.getenv("TTT_SEED") or tostring(os.time())))

-- IDs verified from screenshots: 0-9, 30. Others are logged as idN until confirmed.
local NAMES = { [0] = "Paul", "Law", "Lei", "King", "Yoshimitsu", "Nina", "Hwoarang", "Xiaoyu", "Eddy", "Jin", [30] = "Jun" }
local function cname(id) return NAMES[id] or ("id" .. id) end

local function fld(p, n) return ports[p].fields[n] end
local P = {
  { b = fld(":JVS_PLAYER1", "P1 Button 1"), L = fld(":JVS_PLAYER1", "P1 Left"), R = fld(":JVS_PLAYER1", "P1 Right"),
    D = fld(":JVS_PLAYER1", "P1 Down") },
  { b = fld(":JVS_PLAYER2", "P2 Button 1"), L = fld(":JVS_PLAYER2", "P2 Left"), R = fld(":JVS_PLAYER2", "P2 Right"),
    D = fld(":JVS_PLAYER2", "P2 Down") },
}
local coin1 = fld(":JVS_COIN1", "Coin 1")
local start1, start2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")

local sched, active = {}, {}
local function at(f, field, len) sched[#sched + 1] = { f, field, len or 4 } end
local function release_all() for f, _ in pairs(active) do f:clear_value() end; active = {}; sched = {} end

-- coin/start/random picks from frame t0 (select screen is up ~270 frames after start)
local function schedule_entry(t0)
  sched = {}
  for i = 0, 3 do at(t0 + 10 + 20 * i, coin1) end
  at(t0 + 100, start1); at(t0 + 130, start2)
  for side = 1, 2 do
    local t = t0 + 400
    for _ = 1, 2 do
      local h, v = math.random(-5, 5), math.random(0, 2)
      for _ = 1, math.abs(h) do at(t, h > 0 and P[side].R or P[side].L); t = t + 12 end
      for _ = 1, v do at(t, P[side].D); t = t + 12 end
      at(t, P[side].b); t = t + 60
    end
  end
end

local frame, last_timer, run = 0, 0, 0
local state, t_state = "boot", 0          -- boot -> entry -> match -> done(reset) -> boot
local match_no, team, w1, w2, match_start = 0, nil, 0, 0, 0

local function snap() if os.getenv("TTT_SNAP") then manager.machine.video:snapshot() end end
local function goto_state(s) state = s; t_state = frame end

emu.register_frame_done(function()
  frame = frame + 1
  mem:write_u8(0x243C08, 1)
  for f, n in pairs(active) do if n <= 0 then f:clear_value(); active[f] = nil else active[f] = n - 1 end end
  for _, s in ipairs(sched) do if s[1] == frame then s[2]:set_value(1); active[s[2]] = s[3] end end

  local p1, p2 = mem:read_u32(0x3540B8) / 65536, mem:read_u32(0x3540BC) / 65536
  local timer = mem:read_u16(0x2434E0)
  if timer ~= last_timer and timer > 0 then run = run + 1 else run = 0 end
  last_timer = timer
  local fighting = p1 > 0 and p2 > 0 and run > 5
  local age = frame - t_state

  if state == "boot" then
    if age == 1500 then schedule_entry(frame + 1); goto_state("entry") end
  elseif state == "entry" then
    if fighting then
      match_no = match_no + 1
      team = { cname(mem:read_u16(0x2434D0)), cname(mem:read_u16(0x2434D2)),
               cname(mem:read_u16(0x2434D4)), cname(mem:read_u16(0x2434D6)) }
      w1, w2, match_start = 0, 0, frame
      log(string.format("MATCH %d  P1[%s+%s] vs P2[%s+%s]", match_no, team[1], team[2], team[3], team[4]))
      goto_state("match")
    elseif age > 4000 then
      log("entry failed, resetting"); release_all(); manager.machine:soft_reset(); goto_state("boot")
    end
  elseif state == "match" then
    local n1, n2 = mem:read_u8(0x243C28), mem:read_u8(0x243C2C)
    if n1 ~= w1 or n2 ~= w2 then
      local who = (n1 > w1 and n2 > w2) and "DRAW" or (n1 > w1 and "P1" or "P2")
      w1, w2 = n1, n2
      log(string.format("  round -> %s  (%d-%d)", who, w1, w2)); snap()
      if w1 >= WIN or w2 >= WIN then
        local winner = (w1 >= WIN and w2 >= WIN) and "DRAW" or (w1 >= WIN and "P1" or "P2")
        log(string.format("  RESULT match %d: %s wins %d-%d", match_no, winner, w1, w2))
        csv:write(string.format("%s,%d,%s,%s,%s,%s,%s,%d,%d,%d\n", os.date("%Y-%m-%d %H:%M:%S"), match_no,
          team[1], team[2], team[3], team[4], winner, w1, w2, frame - match_start)); csv:flush()
        goto_state("done")
      end
    elseif age > 30000 then
      log("  match timeout (no result in 30000 frames), resetting"); goto_state("done")
    end
  elseif state == "done" then
    if age == 240 then
      if MAXM > 0 and match_no >= MAXM then log("reached " .. MAXM .. " matches, exit"); manager.machine:exit(); return end
      release_all(); manager.machine:soft_reset(); goto_state("boot")
    end
  end
end)
log("league loaded (win=" .. WIN .. ")")
