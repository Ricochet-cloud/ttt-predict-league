-- probe.lua: list input ports and trace mode/HP while attract mode runs (no input)
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local out = io.open("lua/cpuai/out_probe.txt", "w")
local function log(s) out:write(s .. "\n"); out:flush() end

for tag, port in pairs(manager.machine.ioport.ports) do
  local names = {}
  for name, _ in pairs(port.fields) do names[#names + 1] = name end
  log("PORT " .. tag .. " : " .. table.concat(names, " | "))
end
for tag, dev in pairs(manager.machine.devices) do
  if tag:find("maincpu") then
    for sname, sp in pairs(dev.spaces) do log("SPACE " .. tag .. " " .. sname) end
  end
end

local frame = 0
emu.register_frame_done(function()
  frame = frame + 1
  if frame % 30 == 0 then
    log(string.format("f=%d mode=%02X p1=%.2f p2=%.2f timer=%d",
      frame, mem:read_u8(0x354000), mem:read_u32(0x3540B8) / 65536,
      mem:read_u32(0x3540BC) / 65536, mem:read_u16(0x2434E0)))
  end
end)
