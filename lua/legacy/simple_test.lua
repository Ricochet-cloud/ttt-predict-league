-- simple_test.lua: 가장 간단한 테스트
-- 콘솔 없이 화면에만 표시

local frame = 0

local function on_frame()
  frame = frame + 1

  -- 화면 찾기
  local screen = nil
  for _, s in pairs(manager.machine.screens) do
    screen = s
    break
  end

  if screen then
    screen:draw_text(10, 20, "HELLO WORLD", 0xffffff00, 0xc0000000)
    screen:draw_text(10, 40, "Frame: " .. frame, 0xffffff00, 0xc0000000)
  end
end

emu.register_frame_done(on_frame)
