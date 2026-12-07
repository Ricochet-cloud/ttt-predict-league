-- test_flag.lua: 게임 모드 플래그 테스트
-- 0x354000 근처의 플래그 감시 및 조작

local frame = 0
local mem = manager.machine.devices[":maincpu"].spaces["program"]

local function hp(a) return mem:read_u32(a) / 65536 end

local function on_frame()
  frame = frame + 1

  local screen = nil
  for _, s in pairs(manager.machine.screens) do
    screen = s
    break
  end

  if not screen then return end

  local p1_hp = hp(0x3540B8)
  local p2_hp = hp(0x3540BC)

  -- 주요 주소들 읽기
  local mode_flag = mem:read_u8(0x354000)
  local flag_01 = mem:read_u8(0x354001)
  local flag_02 = mem:read_u8(0x354002)
  local flag_03 = mem:read_u8(0x354003)
  local flag_AC = mem:read_u8(0x3540AC)
  local flag_B4 = mem:read_u8(0x3540B4)

  -- 화면 출력
  screen:draw_text(50, 100, "FLAG TEST", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)

  screen:draw_text(50, 160, string.format("0x354000: %02X (Mode Flag)", mode_flag), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 180, string.format("0x354001-03: %02X %02X %02X", flag_01, flag_02, flag_03), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 200, string.format("0x3540AC: %02X | 0x3540B4: %02X", flag_AC, flag_B4), 0xffffff00, 0xc0000000)

  -- 로깅
  if frame == 100 or frame == 500 or frame == 1000 or frame == 2000 or frame == 3650 or frame == 4000 then
    print(string.format("[FLAG] Frame %4d: Mode=%02X, P1_HP=%.2f, P2_HP=%.2f",
      frame, mode_flag, p1_hp, p2_hp))
  end

  -- 테스트: 게임이 시작되면 플래그를 변경해보기
  if p1_hp > 0 and frame == 3800 then
    print("[FLAG] Testing: Setting 0x354000 to 0x00...")
    screen:draw_text(50, 220, "TEST: Changing flag to 0x00", 0x00ff0000, 0xc0000000)
    mem:write_u8(0x354000, 0x00)
  end

  if frame == 3850 then
    print("[FLAG] Restoring 0x354000 to 0xFE...")
    screen:draw_text(50, 220, "RESTORED: Changed back to 0xFE", 0x0000ff00, 0xc0000000)
    mem:write_u8(0x354000, 0xFE)
  end

  if frame == 4100 then
    print("[FLAG] Test complete")
  end
end

emu.register_frame_done(on_frame)
print("[FLAG] Flag test script loaded")
