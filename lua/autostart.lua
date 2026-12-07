-- autostart.lua : 동전 → 시작 → 캐릭터 선택까지 자동 진행 후 체력 표시
-- 실행: mame.exe tektagtuc1 -window -autoboot_script lua\autostart.lua
local dir = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or ""
local C = dofile(dir .. "common.lua")

local coin1 = C.field(":IN1", "Coin 1")
local coin2 = C.field(":IN1", "Coin 2")
local st1   = C.field(":IN0", "1 Player Start")
local st2   = C.field(":IN0", "2 Players Start")
local p1b1  = C.field(":IN0", "P1 Button 1")
local p2b1  = C.field(":IN0", "P2 Button 1")
local screen = C.screen()

local frame = 0
C.on_frame(function()
  frame = frame + 1
  C.tick_inputs()
  if frame == 900  then C.press(coin1, 6) end
  if frame == 930  then C.press(coin2, 6) end
  if frame == 960  then C.press(st1, 6) end
  if frame == 1000 then C.press(st2, 6) end
  if frame > 1100 and frame < 3300 and frame % 20 == 0 then C.press(p1b1); C.press(p2b1) end
  if screen then
    screen:draw_text(2, 40, string.format("P1 %.2f  P2 %.2f", C.hp(C.ADDR.P1_HP), C.hp(C.ADDR.P2_HP)), 0xffffff00, 0xc0000000)
  end
end)
