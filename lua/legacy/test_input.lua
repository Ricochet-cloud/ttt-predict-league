-- test_input.lua: 입력 포트 직접 접근 테스트
-- P1 입력을 조작할 수 있는지 확인

local frame_count = 0
local test_phase = 0  -- 0=초기화, 1=테스트, 2=로깅
local test_start_frame = 0
local button_on_frame = 0
local button_off_frame = 0

-- 입력 포트 캐시
local input_cache = {
  port0 = nil,
  port1 = nil,
  fields = {}
}

-- 화면에 출력용
local screen = nil

local function find_screen()
  if screen then return end
  for _, s in pairs(manager.machine.screens) do
    screen = s
    break
  end
end

-- 입력 포트 초기화
local function init_inputs()
  if input_cache.port0 then return end

  local ioport = manager.machine.ioport
  if not ioport then return false end

  input_cache.port0 = ioport.ports[":IN0"]
  input_cache.port1 = ioport.ports[":IN1"]

  if not input_cache.port0 then return false end

  -- 주요 필드 캐시
  input_cache.fields = {
    p1_btn1 = input_cache.port0.fields["P1 Button 1"],
    p1_btn2 = input_cache.port0.fields["P1 Button 2"],
    p1_btn3 = input_cache.port0.fields["P1 Button 3"],
    p1_up = input_cache.port0.fields["P1 Up"],
    p1_down = input_cache.port0.fields["P1 Down"],
  }

  print("[TEST] 입력 포트 초기화 완료")
  print("[TEST] P1 Button 1:", input_cache.fields.p1_btn1 and "OK" or "FAILED")

  return true
end

-- 입력 필드 목록 출력
local function print_all_fields()
  if not input_cache.port0 then return end

  print("\n[TEST] :IN0 포트 필드들:")
  for name, field in pairs(input_cache.port0.fields) do
    local val = field:read()
    print(string.format("  %-20s = %d", name, val))
  end

  if input_cache.port1 then
    print("\n[TEST] :IN1 포트 필드들:")
    for name, field in pairs(input_cache.port1.fields) do
      local val = field:read()
      print(string.format("  %-20s = %d", name, val))
    end
  end
end

-- P1 버튼 누르기 테스트
local function test_button_press()
  if not input_cache.fields.p1_btn1 then return end

  if frame_count == test_start_frame then
    -- 버튼 누르기
    print("[TEST] 버튼 누르기 시작")
    input_cache.fields.p1_btn1:set_value(1)
    button_on_frame = frame_count
  elseif frame_count == test_start_frame + 10 then
    -- 버튼 떼기
    print("[TEST] 버튼 놓기")
    input_cache.fields.p1_btn1:clear_value()
    button_off_frame = frame_count
  elseif frame_count == test_start_frame + 30 then
    -- 화면에 결과 출력
    test_phase = 2
  end
end

-- 디버그 화면에 정보 출력
local function draw_debug()
  if not screen then return end

  local y = 10
  local line_height = 10

  screen:draw_text(2, y, "[TEST INPUT]", 0xffffff00, 0xc0000000)
  y = y + line_height

  screen:draw_text(2, y, string.format("Frame: %d", frame_count), 0xffffff00, 0xc0000000)
  y = y + line_height

  if input_cache.fields.p1_btn1 then
    local btn_state = input_cache.fields.p1_btn1:read()
    screen:draw_text(2, y, string.format("P1 Btn1: %s", btn_state ~= 0 and "PRESSED" or "released"),
      btn_state ~= 0 and 0xff0000ff or 0xffffff00, 0xc0000000)
  end
  y = y + line_height

  if button_on_frame > 0 then
    screen:draw_text(2, y, string.format("Test: ON=%d OFF=%d", button_on_frame, button_off_frame),
      0xffffff00, 0xc0000000)
  end

  if test_phase == 0 then
    screen:draw_text(2, y + line_height * 3, "Phase: INIT", 0xffff00ff, 0xc0000000)
  elseif test_phase == 1 then
    screen:draw_text(2, y + line_height * 3, "Phase: TEST (눌렀다 놓기)", 0xff00ff00, 0xc0000000)
  elseif test_phase == 2 then
    screen:draw_text(2, y + line_height * 3, "Phase: DONE (테스트 완료)", 0xff00ffff, 0xc0000000)
  end
end

-- 메인 프레임 콜백
local function on_frame()
  frame_count = frame_count + 1

  find_screen()

  if test_phase == 0 then
    -- 초기화
    if init_inputs() then
      test_phase = 1
      test_start_frame = frame_count + 100
      print("[TEST] 테스트 시작: " .. test_start_frame .. " 프레임에 버튼 누르기")
      print_all_fields()
    end
  elseif test_phase == 1 then
    test_button_press()
  end

  draw_debug()
end

-- 등록
if emu.add_machine_frame_notifier then
  _G.test_input = emu.add_machine_frame_notifier(on_frame)
else
  emu.register_frame_done(on_frame)
end

print("[TEST] Input test script loaded")
print("[TEST] Lua 콘솔 명령어:")
print("  > print_all_fields() : 모든 입력 필드 목록 출력")
