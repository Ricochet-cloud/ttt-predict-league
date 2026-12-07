-- map_grid.lua : learn the select-screen cursor graph (which character each Up/Down/Left/Right
-- press leads to) by exploring with the P1 cursor (hover id at 0x304709). Works for any unlock
-- state. Soft-resets back to a fresh select screen when its timer gets low, keeps exploring
-- until every (character, direction) pair is tried, then writes the edges and exits.
-- Output (TTT_OUT, default lua/cpuai/grid_edges.txt): lines "from dir to".
if _G.TTT_MAPGRID_LOADED then return end
_G.TTT_MAPGRID_LOADED = true

local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ports = manager.machine.ioport.ports
local OUT = os.getenv("TTT_OUT") or "lua/cpuai/grid_edges.txt"
local function fld(p, n) return ports[p].fields[n] end
local DIRS = { "Up", "Down", "Left", "Right" }
local F = {}
for _, d in ipairs(DIRS) do F[d] = fld(":JVS_PLAYER1", "P1 " .. d) end
local coin = fld(":JVS_COIN1", "Coin 1")
local s1, s2 = fld(":JVS_PLAYER1", "1 Player Start"), fld(":JVS_PLAYER2", "2 Players Start")

local edge = {}        -- edge[id][dir] = id (latest observation)
local obs = {}         -- obs["id dir"] = { [to] = count }
local NEED = tonumber(os.getenv("TTT_NEED") or "2")   -- observations wanted per (id, dir)
local function nobs(n, d) local t, k = obs[n .. " " .. d], 0; if t then for _, v in pairs(t) do k = k + v end end; return k end
local nodes = {}
local function add_node(n)
  if not edge[n] then
    edge[n] = {}; table.insert(nodes, n)
    if os.getenv("TTT_SNAP") then manager.machine.video:snapshot() end   -- banner shows the name
    print("new id " .. n)
  end
end

local function bfs_path(src)          -- shortest known path from src to a node with an untried dir
  local prev, q, seen = {}, { src }, { [src] = true }
  local i = 1
  while q[i] do
    local n = q[i]; i = i + 1
    for _, d in ipairs(DIRS) do
      if nobs(n, d) < NEED then             -- not observed enough: walk to n, then press d
        local path, c = { d }, n
        while c ~= src do table.insert(path, 1, prev[c][2]); c = prev[c][1] end
        return path
      end
    end
    for _, d in ipairs(DIRS) do
      local m = edge[n][d]
      if m and not seen[m] then seen[m] = true; prev[m] = { n, d }; table.insert(q, m) end
    end
  end
  return nil
end

local fr, phase, t0 = 0, "boot", 0
local plan, held, cycles = nil, nil, 0
local function finish()
  local f = io.open(OUT, "w")
  table.sort(nodes)
  for _, n in ipairs(nodes) do
    for _, d in ipairs(DIRS) do
      local parts = {}
      for to, k in pairs(obs[n .. " " .. d] or {}) do table.insert(parts, to .. "x" .. k) end
      f:write(string.format("%d %s %s  [%s]\n", n, d, tostring(edge[n][d]), table.concat(parts, " ")))
    end
  end
  f:close()
  manager.machine:exit()
end

emu.register_frame_done(function()
  fr = fr + 1
  mem:write_u8(0x243C08, 1)
  local age = fr - t0
  if phase == "boot" then
    if age >= 1500 then phase = "entry"; t0 = fr end
  elseif phase == "entry" then
    for k = 0, 3 do
      if age == 10 + k * 15 then coin:set_value(1) elseif age == 16 + k * 15 then coin:clear_value() end
    end
    if age == 100 then s1:set_value(1) elseif age == 106 then s1:clear_value() end
    if age == 130 then s2:set_value(1) elseif age == 136 then s2:clear_value() end
    if age >= 400 then phase = "explore"; t0 = fr; plan = nil; held = nil end
  elseif phase == "explore" then
    local step = age % 40
    if age >= 1700 then                  -- select timer getting low: start over
      for _, d in ipairs(DIRS) do F[d]:clear_value() end
      cycles = cycles + 1
      if cycles > 40 then finish() return end
      phase = "boot"; t0 = fr; manager.machine:soft_reset()
      return
    end
    if step == 0 then
      local cur = mem:read_u8(0x304709)
      add_node(cur)
      if held then
        edge[held[1]][held[2]] = cur
        local key = held[1] .. " " .. held[2]
        obs[key] = obs[key] or {}; obs[key][cur] = (obs[key][cur] or 0) + 1
        held = nil
      end
      if plan and plan.expect and plan.expect ~= cur then plan = nil end   -- graph was wrong: replan
      if not plan or #plan == 0 then plan = bfs_path(cur) end
      if not plan then finish() return end
      local d = table.remove(plan, 1)
      held = { cur, d }                          -- every press is an observation
      plan.expect = edge[cur][d]
      F[d]:set_value(1)
      plan.last = d
    elseif step == 6 and plan and plan.last then
      F[plan.last]:clear_value()
    end
  end
end)


