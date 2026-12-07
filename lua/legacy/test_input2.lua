-- test_input2.lua: 간단한 입력 테스트
print("[TEST] Script loaded!")

local frame = 0
local ioport = manager.machine.ioport

local function on_frame()
  frame = frame + 1

  -- 화면 찾기
  local screen = nil
  for _, s in pairs(manager.machine.screens) do
    screen = s
    break
  end

  -- 초기화
  if frame == 1 then
    print("[TEST] Frame 1: Initializing...")
  end

  -- 화면에 그리기
  if screen then
    screen:draw_text(50, 100, "TEST INPUT WORKS!", 0xffffff00, 0xc0000000)
    screen:draw_text(50, 120, "Frame: " .. frame, 0xffffff00, 0xc0000000)
  end

  -- 100프레임 후 버튼 테스트
  if frame == 100 then
    print("[TEST] Frame 100: Pressing button...")
    if ioport and ioport.ports[":IN0"] then
      local btn = ioport.ports[":IN0"].fields["P1 Button 1"]
      if btn then
        btn:set_value(1)
        print("[TEST] Button pressed")
      else
        print("[TEST] Button field not found!")
      end
    else
      print("[TEST] IOPort not accessible!")
    end
  end

  if frame == 110 then
    print("[TEST] Frame 110: Releasing button...")
    if ioport and ioport.ports[":IN0"] then
      local btn = ioport.ports[":IN0"].fields["P1 Button 1"]
      if btn then
        btn:clear_value()
        print("[TEST] Button released")
      end
    end
  end

  if frame == 200 then
    screen:draw_text(50, 140, "TEST COMPLETE!", 0x00ff00ff, 0xc0000000)
  end
end

emu.register_frame_done(on_frame)
print("[TEST] Callback registered!")
