local m = manager.machine
local P = m.ioport.ports
local function F(port, name) return P[port].fields[name] end
local coin1, st1 = F(":IN1","Coin 1"), F(":IN0","1 Player Start")
local coin2, st2 = F(":IN1","Coin 2"), F(":IN0","2 Players Start")
local p1b1 = F(":IN0","P1 Button 1")
local held = {}
local function press(f, n) f:set_value(1); held[f] = n end
local frame = 0
emu.register_frame_done(function()
  frame = frame + 1
  for f, n in pairs(held) do if n <= 0 then f:clear_value(); held[f] = nil else held[f] = n - 1 end end
  if frame == 900 then press(coin1, 6) end
  if frame == 930 then press(coin2, 6) end
  if frame == 960 then press(st1, 6) end
  if frame == 1000 then press(st2, 6) end
  if frame > 1100 and frame < 3300 and frame % 20 == 0 then press(p1b1, 4) end
  if frame == 3780 then m:save("fight"); print("SAVED") end
  if frame == 3800 then m.video:snapshot() end
end)
