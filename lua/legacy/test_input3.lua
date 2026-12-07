-- test_input3.lua: 입력 테스트 + 체력 표시
print("[TEST] Script loaded!")

local frame = 0
local ioport = manager.machine.ioport
local mem = manager.machine.devices[":maincpu"].spaces["program"]

local function hp(a)
  return mem:read_u32(a) / 65536
end

local function on_frame()
  frame = frame + 1

  -- 화면 찾기
  local screen = nil
  for _, s in pairs(manager.machine.screens) do
    screen = s
    break
  end

  if not screen then return end

  -- 체력 읽기
  local p1_hp = hp(0x3540B8)
  local p2_hp = hp(0x3540BC)

  -- 화면에 그리기
  screen:draw_text(50, 100, "TEST INPUT v3", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, "Frame: " .. frame, 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f", p1_hp), 0xff0000ff, 0xc0000000)
  screen:draw_text(50, 160, string.format("P2 HP: %.2f", p2_hp), 0x0000ffff, 0xc0000000)

  -- 테스트 상태 표시
  if frame < 100 then
    screen:draw_text(50, 180, "Status: Waiting...", 0xffff0000, 0xc0000000)
  elseif frame < 110 then
    screen:draw_text(50, 180, "Status: BUTTON PRESSED!", 0x00ff0000, 0xc0000000)
  elseif frame < 200 then
    screen:draw_text(50, 180, "Status: Waiting (button released)", 0xffffff00, 0xc0000000)
  else
    screen:draw_text(50, 180, "Status: TEST COMPLETE!", 0x00ff00ff, 0xc0000000)
  end

  -- 100프레임 후 버튼 누르기
  if frame == 100 then
    print("[TEST] Frame 100: Pressing P1 Button 1...")
    if ioport and ioport.ports[":IN0"] then
      local btn = ioport.ports[":IN0"].fields["P1 Button 1"]
      if btn then
        btn:set_value(1)
        print("[TEST] Button 1 SET")
      else
        print("[TEST] Button field not found!")
      end
    end
  end

  -- 110프레임에서 버튼 떼기
  if frame == 110 then
    print("[TEST] Frame 110: Releasing button...")
    if ioport and ioport.ports[":IN0"] then
      local btn = ioport.ports[":IN0"].fields["P1 Button 1"]
      if btn then
        btn:clear_value()
        print("[TEST] Button 1 CLEARED")
      end
    end
  end

  -- 300프레임에서 완료
  if frame == 300 then
    print("[TEST] Test complete!")
    print(string.format("[TEST] Final: P1 HP=%.2f, P2 HP=%.2f", p1_hp, p2_hp))
  end
end

emu.register_frame_done(on_frame)
print("[TEST] Callback registered!")
