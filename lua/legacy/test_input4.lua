-- test_input4.lua: 게임 시작 후 입력 테스트
print("[TEST] Script loaded!")

local frame = 0
local ioport = manager.machine.ioport
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local game_started = false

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

  -- 게임 시작 감지 (P1 HP > 0)
  if not game_started and p1_hp > 0 then
    game_started = true
    print("[TEST] GAME STARTED at frame " .. frame)
  end

  -- 화면에 그리기
  screen:draw_text(50, 100, "TEST INPUT v4", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, "Frame: " .. frame, 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f", p1_hp), 0xff0000ff, 0xc0000000)
  screen:draw_text(50, 160, string.format("P2 HP: %.2f", p2_hp), 0x0000ffff, 0xc0000000)

  local status = "Demo (waiting for game)..."
  local color = 0xffff0000

  if game_started then
    if frame < 3800 then
      status = "Game started! Testing in 10 frames..."
      color = 0xffffff00
    elseif frame < 3810 then
      status = "BUTTON PRESSED!"
      color = 0x00ff0000
    elseif frame < 3900 then
      status = "Button released, checking P2 HP..."
      color = 0xffffff00
    else
      status = "TEST COMPLETE!"
      color = 0x00ff00ff
    end
  end

  screen:draw_text(50, 180, "Status: " .. status, color, 0xc0000000)

  -- 게임 시작 10프레임 후 버튼 누르기
  if game_started and frame == 3810 then
    print("[TEST] Frame " .. frame .. ": Pressing P1 Button 1...")
    if ioport and ioport.ports[":IN0"] then
      local btn = ioport.ports[":IN0"].fields["P1 Button 1"]
      if btn then
        btn:set_value(1)
        print("[TEST] Button 1 SET")
      end
    end
  end

  -- 버튼 떼기
  if game_started and frame == 3820 then
    print("[TEST] Frame " .. frame .. ": Releasing button...")
    if ioport and ioport.ports[":IN0"] then
      local btn = ioport.ports[":IN0"].fields["P1 Button 1"]
      if btn then
        btn:clear_value()
        print("[TEST] Button 1 CLEARED")
      end
    end
  end

  -- 완료
  if game_started and frame == 3900 then
    print("[TEST] Test complete!")
    print(string.format("[TEST] Final: P1 HP=%.2f, P2 HP=%.2f", p1_hp, p2_hp))
  end
end

emu.register_frame_done(on_frame)
print("[TEST] Callback registered!")
