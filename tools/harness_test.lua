local m = manager.machine
local mem = m.devices[":maincpu"].spaces["program"]
local list = {}
local path = os.getenv("CANDS")
if path and path ~= "" then
  for line in io.lines(path) do
    local a, v = line:match("(%x+) (%d+)")
    if a then list[#list+1] = {tonumber(a,16), tonumber(v)} end
  end
end
local frame, loaded = 0, false
emu.register_frame_done(function()
  frame = frame + 1
  if not loaded then m:load("fight"); loaded = true; return end
  if frame == 3 then print(string.format("START P1=%.3f P2=%.3f", mem:read_u32(0x3540B8)/65536, mem:read_u32(0x3540BC)/65536)) end
  for _, e in ipairs(list) do mem:write_u8(e[1], e[2]) end
  if frame == 1300 then
    print(string.format("RESULT n=%d P1=%.3f P2=%.3f", #list, mem:read_u32(0x3540B8)/65536, mem:read_u32(0x3540BC)/65536))
    if os.getenv("SNAP") then m.video:snapshot() end
    m:exit()
  end
end)
