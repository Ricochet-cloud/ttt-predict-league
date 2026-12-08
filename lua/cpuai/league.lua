-- league.lua : random-team CPU vs CPU league loop (MAME 0.289, tektagtuc1, 2P versus mode)
--   0x243C08 = 1      -> game's own CPU AI controls both sides (held every frame, from before coin-in)
--   0x2434D0/D2 (u16) -> P1 team (lead, partner) character IDs; 0x2434D4/D6 -> P2 team
--   0x243C28 / 0x243C2C (u8) -> P1 / P2 round wins in the current match
--   0x2434E0 (u16)    -> round timer (counts down from 4260 while fighting)
-- One match per cycle: coin x4, both starts, uniform random teams (2 different characters per side out of
-- all selectable, 33 with the hidden ones unlocked) picked by steering each cursor to its target, fight until a side reaches WIN rounds,
-- write result, soft reset, repeat.
-- env: TTT_SEED, TTT_OUT (log), TTT_CSV (results csv), TTT_WIN (rounds to win, default 2),
--      TTT_MATCHES (stop after N matches), TTT_SNAP=1 (snapshot at each round end),
--      TTT_LEVEL (CPU difficulty 0-8, default 8 = EX SUPER HARD; "keep" = use the save's setting)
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
-- results keep accumulating across runs: count existing rows so match numbers continue
-- Game options "DIFFICULTY LEVEL" (test menu): 0 EASY, 1 MEDIUM, 2 HARD, 3 VERY HARD, 4 ULTRA HARD, 5 ULTRA HARD1,
-- 6 ULTRA HARD2, 7 SUPER HARD, 8 EX SUPER HARD. Stored at nvram offset 0x2B3; at run time the game keeps it at
-- 0x24356E (work copy) and 0x3A66BB (nvram shadow). The league writes both every frame and records the value.
local LEVEL_NAMES = { [0] = "EASY", "MEDIUM", "HARD", "VERY HARD", "ULTRA HARD", "ULTRA HARD1", "ULTRA HARD2",
  "SUPER HARD", "EX SUPER HARD" }
local LEVEL = os.getenv("TTT_LEVEL") or "8"
LEVEL = (LEVEL ~= "keep") and tonumber(LEVEL) or nil
local HEADER = "time,match,p1_lead,p1_partner,p2_lead,p2_partner,winner,p1_rounds,p2_rounds,frames,level"
local existing = 0
do
  local f = io.open(CSV, "r")
  if f then
    local first = f:read("l")
    f:close()
    if first and first ~= HEADER then        -- results from an older format (no level column): keep them apart
      os.rename(CSV, (CSV:gsub("%.csv$", "")) .. "_old_" .. os.date("%Y%m%d%H%M%S") .. ".csv")
    else
      f = io.open(CSV, "r"); for _ in f:lines() do existing = existing + 1 end; f:close()
    end
  end
end
local newcsv = existing == 0
local base_matches = math.max(existing - 1, 0)   -- minus header
local csv = io.open(CSV, "a")
if newcsv then csv:write(HEADER .. "\n") end
math.randomseed(tonumber(os.getenv("TTT_SEED") or tostring(os.time())))

-- All IDs verified from the select-screen name banner (2026-12-08). 20 base + 13 hidden characters.
local NAMES = { [0] = "Paul", "Law", "Lei", "King", "Yoshimitsu", "Nina", "Hwoarang", "Xiaoyu", "Eddy", "Jin",
  [10] = "Julia", [11] = "Kuma", [12] = "Bryan", [13] = "Heihachi", [14] = "Ogre", [16] = "GunJack", [17] = "Roger",
  [18] = "Anna", [19] = "Kazuya", [20] = "TrueOgre", [21] = "Jack2", [22] = "PJack", [23] = "Michelle",
  [24] = "Wang", [25] = "Lee", [26] = "ArmorKing", [27] = "Ganryu", [28] = "Kunimitsu", [29] = "Devil",
  [30] = "Jun", [31] = "Bruce", [32] = "Baek", [15] = "Tetsujin", [33] = "id33" }
-- Tetsujin is 37 under the select cursor but 15 in the team slots (0x2434D0..): compare/record team IDs
local TEAM_ID = { [37] = 15 }
local function team_id(sel) return TEAM_ID[sel] or sel end
local function cname(id) return NAMES[id] or ("id" .. id) end

local function fld(p, n) return ports[p].fields[n] end
local P = {
  { bt = { fld(":JVS_PLAYER1", "P1 Button 1"), fld(":JVS_PLAYER1", "P1 Button 2"), fld(":JVS_PLAYER1", "P1 Button 3"), fld(":JVS_PLAYER1", "P1 Button 4") },
    b = fld(":JVS_PLAYER1", "P1 Button 1"), L = fld(":JVS_PLAYER1", "P1 Left"), R = fld(":JVS_PLAYER1", "P1 Right"),
    U = fld(":JVS_PLAYER1", "P1 Up"), D = fld(":JVS_PLAYER1", "P1 Down"), hover = 0x304709 },
  { bt = { fld(":JVS_PLAYER2", "P2 Button 1"), fld(":JVS_PLAYER2", "P2 Button 2"), fld(":JVS_PLAYER2", "P2 Button 3"), fld(":JVS_PLAYER2", "P2 Button 4") },
    b = fld(":JVS_PLAYER2", "P2 Button 1"), L = fld(":JVS_PLAYER2", "P2 Left"), R = fld(":JVS_PLAYER2", "P2 Right"),
    U = fld(":JVS_PLAYER2", "P2 Up"), D = fld(":JVS_PLAYER2", "P2 Down"), hover = 0x30471D },
}
local coin1 = fld(":JVS_COIN1", "Coin 1")
local start1, start2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")

-- Select screen (versus). Columns 1..10, rows 0..3. 0x304709 / 0x30471D (u8) = character under the P1 / P2
-- cursor (valid for both picks). Rows 1 and 2 are full and wrap left/right; rows 0 and 3 only exist once the
-- hidden characters are unlocked (nvram save). Row 0 has "?" boxes at columns 2 and 9 (random pick; their
-- hover value cycles), so the cursor never goes there. Tetsujin (37) is an invisible 7th cell at row 3 column 9,
-- reached with Right from Roger; Up does nothing there.
local GRID = {
  [0] = { [3] = 28, [4] = 19, [5] = 31, [6] = 11, [7] = 21, [8] = 25 },
  [1] = { 32, 23, 26, 16, 18, 12, 13, 27, 10, 30 },
  [2] = { 7, 4, 5, 1, 6, 8, 0, 3, 2, 9 },           -- P1 cursor starts on 7, P2 on 9
  [3] = { [3] = 24, [4] = 22, [5] = 29, [6] = 20, [7] = 14, [8] = 17, [9] = 37 },
}
local HIDDEN = os.getenv("TTT_HIDDEN") ~= "0"     -- TTT_HIDDEN=0: only the 20 base characters (locked save)
local POS, POOL = {}, {}
for r = 0, 3 do
  for c = 1, 10 do
    local id = GRID[r][c]
    if id then
      POS[id] = { r, c }
      if HIDDEN or r == 1 or r == 2 then POOL[#POOL + 1] = id end
    end
  end
end

-- one cursor move from cur to target: returns "U", "D", "L" or "R"
local function next_move(cp, tp)
  local cr, cc, tr, tc = cp[1], cp[2], tp[1], tp[2]
  if cr == tr then
    if cr == 1 or cr == 2 then return ((tc - cc) % 10 <= 5) and "R" or "L" end
    return tc > cc and "R" or "L"                  -- rows 0 / 3: no wrapping (keeps off the "?" boxes)
  end
  if cr == 0 then return "D" end
  if cr == 3 then return cc == 9 and "L" or "U" end
  local ec = (tc == 9 and tr == 3) and 8 or tc     -- column to change rows in (Tetsujin: enter at Roger)
  if tr == 0 or tr == 3 then
    local near = (tr == 0) and 1 or 2
    if cr ~= near then return cr < near and "D" or "U" end
    if cc ~= ec then return ((ec - cc) % 10 <= 5) and "R" or "L" end
    return tr == 0 and "U" or "D"
  end
  return tr < cr and "U" or "D"                    -- between rows 1 and 2
end
-- Alternate characters share a cell and are chosen by the confirm button (checked with snapshots 2026-12-08):
-- Roger + button 4 = Alex, Eddy + 3 = Tiger, Devil + 3 = Angel, Kuma + 4 = Panda. The other buttons give the
-- regular character in different costumes. The team slots (0x2434D0..) hold the same ID either way.
local ALT = { [17] = { [4] = "Alex" }, [8] = { [3] = "Tiger" }, [29] = { [3] = "Angel" }, [11] = { [4] = "Panda" } }
-- draw pool: one entry per character (alternates are their own entry), each with the buttons that give it
local ENTRIES = {}
for _, id in ipairs(POOL) do
  local regular = {}
  for bt = 1, 4 do
    if ALT[id] and ALT[id][bt] then ENTRIES[#ENTRIES + 1] = { id = id, btns = { bt } }
    else regular[#regular + 1] = bt end
  end
  ENTRIES[#ENTRIES + 1] = { id = id, btns = regular }
end
-- uniform random team: 2 different characters from the selectable pool (TTT_FIXED overrides for tests)
local fixed = {}
for t in string.gmatch(os.getenv("TTT_FIXED") or "", "[^;]+") do
  local ids = {}; for n in string.gmatch(t, "%d+") do ids[#ids + 1] = tonumber(n) end
  fixed[#fixed + 1] = ids
end
-- TTT_BTN: buttons (1-4) used to confirm each pick, same layout as TTT_FIXED (tests)
local btnfixed = {}
for t in string.gmatch(os.getenv("TTT_BTN") or "", "[^;]+") do
  local ids = {}; for n in string.gmatch(t, "%d+") do ids[#ids + 1] = tonumber(n) end
  btnfixed[#btnfixed + 1] = ids
end
local function draw_teams(n)
  if fixed[n] then
    local a, b = { fixed[n][1], fixed[n][2] }, { fixed[n][3], fixed[n][4] }
    local bt = btnfixed[n]
    if bt then a.btns = { bt[1], bt[2] }; b.btns = { bt[3], bt[4] } end
    return a, b
  end
  local function one()
    local a = ENTRIES[math.random(#ENTRIES)]
    local b; repeat b = ENTRIES[math.random(#ENTRIES)] until b.id ~= a.id     -- two different cells
    local function btn(e) return e.btns[math.random(#e.btns)] end              -- random costume button
    return { a.id, b.id, btns = { btn(a), btn(b) } }
  end
  return one(), one()
end
-- name of a pick: the alternate character when that cell was confirmed with its alternate button
local function pick_name(id, button)
  local t = team_id(id)
  return (ALT[t] and button and ALT[t][button]) or cname(t)
end

local sched, active = {}, {}
local function at(f, field, len) sched[#sched + 1] = { f, field, len or 4 } end
local function hold(field, len) field:set_value(1); active[field] = len or 4 end

-- per-side cursor controller: walks the cursor to each target and confirms it
local nav = nil
local function release_all()
  for f, _ in pairs(active) do f:clear_value() end; active = {}; sched = {}; nav = nil
end

local function schedule_entry(t0, teams)
  sched = {}
  for i = 0, 3 do at(t0 + 10 + 20 * i, coin1) end
  at(t0 + 100, start1); at(t0 + 130, start2)
  nav = { start = t0 + 330, side = {
    { targets = teams[1], btns = teams[1].btns, k = 1, next = 0, stable = 0, tries = 0 },
    { targets = teams[2], btns = teams[2].btns, k = 1, next = 0, stable = 0, tries = 0 } } }
end

local function nav_step(f)
  if not nav or f < nav.start then return end
  for s = 1, 2 do
    local st, io = nav.side[s], P[s]
    local target = st.targets[st.k]
    if target and f >= st.next then
      local cur = mem:read_u8(io.hover)
      st.tries = st.tries + 1
      if os.getenv("TTT_NAVDEBUG") then log(string.format("    nav f=%d side=%d k=%d target=%d cur=%d", f, s, st.k, target, cur)) end
      if cur == target then
        st.stable = st.stable + 1
        if st.stable >= 2 then hold(io.bt[(st.btns and st.btns[st.k]) or 1]); st.k = st.k + 1; st.stable = 0; st.next = f + 60
        else st.next = f + 4 end
      else
        st.stable = 0
        local cp, tp = POS[cur], POS[target]
        -- after a pick the cursor stays on that cell, but a shared cell (Roger/Alex, ...) then shows its other
        -- character: an unknown value right after a pick means "still on the cell just picked"
        if not cp and st.k > 1 then cp = POS[st.targets[st.k - 1]] end
        if not cp then hold(io.D)                       -- cursor somewhere unexpected: nudge back down
        else hold(io[next_move(cp, tp)]) end
        st.next = f + 14
      end
    end
  end
end

local frame, last_timer, run = 0, 0, 0
local state, t_state = "boot", 0          -- boot -> entry -> match -> done(reset) -> boot
local match_no, team, w1, w2, match_start = base_matches, nil, 0, 0, 0
local planned, planned_btn = nil, {}

local function snap() if os.getenv("TTT_SNAP") then manager.machine.video:snapshot() end end
local function goto_state(s) state = s; t_state = frame end

emu.register_frame_done(function()
  frame = frame + 1
  mem:write_u8(0x243C08, 1)
  if LEVEL then mem:write_u8(0x24356E, LEVEL); mem:write_u8(0x3A66BB, LEVEL) end
  for f, n in pairs(active) do if n <= 0 then f:clear_value(); active[f] = nil else active[f] = n - 1 end end
  for _, s in ipairs(sched) do if s[1] == frame then s[2]:set_value(1); active[s[2]] = s[3] end end

  local p1, p2 = mem:read_u32(0x3540B8) / 65536, mem:read_u32(0x3540BC) / 65536
  local timer = mem:read_u16(0x2434E0)
  if timer ~= last_timer and timer > 0 then run = run + 1 else run = 0 end
  last_timer = timer
  local fighting = p1 > 0 and p2 > 0 and run > 5
  local age = frame - t_state

  if state == "boot" then
    if age == 1500 then
      local a, b = draw_teams(match_no - base_matches + 1); planned = { a[1], a[2], b[1], b[2] }
      planned_btn = { a.btns and a.btns[1], a.btns and a.btns[2], b.btns and b.btns[1], b.btns and b.btns[2] }
      schedule_entry(frame + 1, { a, b }); goto_state("entry")
    end
  elseif state == "entry" then
    nav_step(frame)
    if fighting then
      nav = nil
      match_no = match_no + 1
      team = { cname(mem:read_u16(0x2434D0)), cname(mem:read_u16(0x2434D2)),
               cname(mem:read_u16(0x2434D4)), cname(mem:read_u16(0x2434D6)) }
      w1, w2, match_start = 0, 0, frame
      local got = { mem:read_u16(0x2434D0), mem:read_u16(0x2434D2), mem:read_u16(0x2434D4), mem:read_u16(0x2434D6) }
      local ok = true
      for k = 1, 4 do if got[k] ~= team_id(planned[k]) then ok = false end end
      -- a slot that is what we steered to was confirmed with the planned button, so its alternate is known
      for k = 1, 4 do if got[k] == team_id(planned[k]) then team[k] = pick_name(planned[k], planned_btn[k]) end end
      log(string.format("MATCH %d  P1[%s+%s] vs P2[%s+%s]  ids=%d,%d,%d,%d %s", match_no, team[1], team[2], team[3], team[4],
        got[1], got[2], got[3], got[4], ok and "(as drawn)" or string.format("(MISMATCH drawn %d,%d,%d,%d)", planned[1], planned[2], planned[3], planned[4])))
      snap()
      goto_state("match")
    elseif age > 4000 then
      log("entry failed, resetting"); release_all(); manager.machine:soft_reset(); goto_state("boot")
    end
  elseif state == "match" then
    if os.getenv("TTT_ONLYSTART") then
      if age == 90 then manager.machine.video:snapshot(); log("  (start-only test, snapshot taken)"); goto_state("done") end
      return
    end
    local n1, n2 = mem:read_u8(0x243C28), mem:read_u8(0x243C2C)
    if n1 ~= w1 or n2 ~= w2 then
      local who = (n1 > w1 and n2 > w2) and "DRAW" or (n1 > w1 and "P1" or "P2")
      w1, w2 = n1, n2
      log(string.format("  round -> %s  (%d-%d)", who, w1, w2)); snap()
      if w1 >= WIN or w2 >= WIN then
        local winner = (w1 >= WIN and w2 >= WIN) and "DRAW" or (w1 >= WIN and "P1" or "P2")
        log(string.format("  RESULT match %d: %s wins %d-%d", match_no, winner, w1, w2))
        csv:write(string.format("%s,%d,%s,%s,%s,%s,%s,%d,%d,%d,%d\n", os.date("%Y-%m-%d %H:%M:%S"), match_no,
          team[1], team[2], team[3], team[4], winner, w1, w2, frame - match_start, mem:read_u8(0x24356E))); csv:flush()
        goto_state("done")
      end
    elseif age > 30000 then
      log("  match timeout (no result in 30000 frames), resetting"); goto_state("done")
    end
  elseif state == "done" then
    if age == 240 then
      if MAXM > 0 and match_no - base_matches >= MAXM then log("reached " .. MAXM .. " matches, exit"); manager.machine:exit(); return end
      release_all(); manager.machine:soft_reset(); goto_state("boot")
    end
  end
end)
log(string.format("league loaded (win=%d, csv=%s, existing matches=%d, level=%s)", WIN, CSV, base_matches,
  LEVEL and (LEVEL .. " " .. (LEVEL_NAMES[LEVEL] or "?")) or "save setting"))









