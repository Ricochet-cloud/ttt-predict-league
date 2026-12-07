-- force_test.lua: for each test, enter 2P versus, let the cursors pick, then force team IDs into memory
-- (written every frame until the fight starts), snapshot 90 frames into the fight, read back, soft reset.
-- env: TTT_TESTS = "a,b,c,d;a,b,c,d;..." (P1 lead, P1 partner, P2 lead, P2 partner), TTT_MODE (label)
if _G.TTT_FORCE_LOADED then return end
_G.TTT_FORCE_LOADED = true
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local LABEL = os.getenv("TTT_MODE") or "f"
local out = io.open("lua/cpuai/force/log_" .. LABEL .. ".txt", "w")
local function log(s) out:write(s .. "\n"); out:flush() end

local tests = {}
for t in string.gmatch(os.getenv("TTT_TESTS") or "", "[^;]+") do
  local ids = {}
  for n in string.gmatch(t, "%d+") do ids[#ids + 1] = tonumber(n) end
  tests[#tests + 1] = ids
end
local SLOTS = { 0x2434D0, 0x2434D2, 0x2434D4, 0x2434D6 }
local SLOTS2 = { 0x243BC8, 0x243900, 0x243BCC, 0x243904 }   -- second copy found in the dump search
local USE2 = os.getenv("TTT_SLOTS2") == "1"
local HOVER = nil   -- TTT_HOVER = "35401C,35402A"
if os.getenv("TTT_HOVER") then
  HOVER = {}
  for a in string.gmatch(os.getenv("TTT_HOVER"), "%x+") do HOVER[#HOVER + 1] = tonumber(a, 16) end
end

local function fld(p, n) return ports[p].fields[n] end
local b1, b2 = fld(":JVS_PLAYER1", "P1 Button 1"), fld(":JVS_PLAYER2", "P2 Button 1")
local coin1 = fld(":JVS_COIN1", "Coin 1")
local start1, start2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")
local sched, active = {}, {}
local function at(f, field) sched[#sched + 1] = { f, field } end
local function entry(t0)
  sched = {}
  for i = 0, 3 do at(t0 + 10 + 20 * i, coin1) end
  at(t0 + 100, start1); at(t0 + 130, start2)
  at(t0 + 400, b1); at(t0 + 400, b2); at(t0 + 460, b1); at(t0 + 460, b2)
end

local frame, t_state, state, k, last_timer, run = 0, 0, "boot", 1, 0, 0
local snapn = 0
emu.register_frame_done(function()
  frame = frame + 1
  mem:write_u8(0x243C08, 1)
  for f, n in pairs(active) do if n <= 0 then f:clear_value(); active[f] = nil else active[f] = n - 1 end end
  for _, s in ipairs(sched) do if s[1] == frame then s[2]:set_value(1); active[s[2]] = 4 end end
  local p1, p2 = mem:read_u32(0x3540B8) / 65536, mem:read_u32(0x3540BC) / 65536
  local timer = mem:read_u16(0x2434E0)
  if timer ~= last_timer and timer > 0 then run = run + 1 else run = 0 end
  last_timer = timer
  local age = frame - t_state
  local ids = tests[k]
  if not ids then log("ALL DONE"); manager.machine:exit(); return end

  if state == "boot" and age == 1500 then entry(frame + 1); state = "entry"; t_state = frame
  elseif state == "entry" then
    if HOVER then
      -- write the "hovered character" for each side, then the scheduled confirm press picks it
      local pick = (age < 460) and 0 or 1
      if age >= 370 and age < 540 then
        mem:write_u8(HOVER[1], ids[1 + pick]); mem:write_u8(HOVER[2], ids[3 + pick])
      end
    elseif age >= 380 then for i = 1, 4 do mem:write_u16(SLOTS[i], ids[i]); if USE2 then mem:write_u16(SLOTS2[i], ids[i]) end end end
    if p1 > 0 and p2 > 0 and run > 5 then state = "fight"; t_state = frame end
    if age > 5000 then log(string.format("TEST %d ids=%s FAIL(no fight)", k, table.concat(ids, ","))); state = "next"; t_state = frame end
  elseif state == "fight" and age == 90 then
    local got = {}
    for i = 1, 4 do got[i] = mem:read_u16(SLOTS[i]) end
    manager.machine.video:snapshot()
    log(string.format("TEST %d ids=%s read=%s p1hp=%.2f p2hp=%.2f snap=%04d", k, table.concat(ids, ","),
      table.concat(got, ","), p1, p2, snapn))
    snapn = snapn + 1
    state = "next"; t_state = frame
  elseif state == "next" and age == 30 then
    k = k + 1
    for f, _ in pairs(active) do f:clear_value() end; active = {}; sched = {}
    manager.machine:soft_reset(); state = "boot"; t_state = frame
  end
end)
log("force_test loaded, tests=" .. #tests)

