-- ttt_input_trace.lua: 입력 포트 모니터링 및 1P CPU 조작
-- 목표: P1 입력을 가로채고 CPU로 조작하기

local mem = manager.machine.devices[":maincpu"].spaces["program"]

-- 메모리 주소
local ADDR = {
  P1_HP  = 0x3540B8, P2_HP  = 0x3540BC,
  P1_RED = 0x3540C8, P2_RED = 0x3540CC,
  DEMO_TIMER = 0x2434E0, -- 데모 카운터
}

-- 입력 포트 필드 캐시
local input_ports = {}
local function init_inputs()
  if next(input_ports) then return end

  local ioport = manager.machine.ioport
  if not ioport or not ioport.ports then return end

  -- :IN0 포트 필드들
  for port_tag, port_obj in pairs(ioport.ports) do
    if port_tag == ":IN0" or port_tag == ":IN1" then
      for field_name, field_obj in pairs(port_obj.fields) do
        input_ports[field_name] = field_obj
      end
    end
  end

  print("[TTT] Input ports initialized:", next(input_ports) and "OK" or "FAILED")
end

-- 프레임 카운터
local frame_count = 0
local game_started = false
local is_demo = true

local function hp(a) return mem:read_u32(a) / 65536 end
local function demo_timer() return mem:read_u16(ADDR.DEMO_TIMER) end

-- P1 간단한 봇
local function simple_bot()
  if not game_started or is_demo then return end

  local p1_hp = hp(ADDR.P1_HP)
  local p2_hp = hp(ADDR.P2_HP)

  -- 이 부분은 나중에 복잡한 로직으로 대체될 예정
  -- 일단 프레임 패턴으로 약간 움직이게
  local pattern = frame_count % 60

  -- 간단히: 60프레임마다 버튼 한 번씩
  if pattern == 0 then
    local btn = input_ports["P1 Button 1"]
    if btn then btn:set_value(1) end
  elseif pattern == 10 then
    local btn = input_ports["P1 Button 1"]
    if btn then btn:clear_value() end
  end
end

local screen
local function find_screen()
  if not screen then
    for _, s in pairs(manager.machine.screens) do
      screen = s
      break
    end
  end
end

local function draw_debug()
  if not screen then return end

  local p1_hp = hp(ADDR.P1_HP)
  local p2_hp = hp(ADDR.P2_HP)
  local dtimer = demo_timer()

  screen:draw_text(2, 20, string.format("[Frame %d]", frame_count), 0xffffff00, 0xc0000000)
  screen:draw_text(2, 30, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)
  screen:draw_text(2, 40, string.format("Demo: %s | Timer: %d", is_demo and "YES" or "NO", dtimer), 0xffffff00, 0xc0000000)
  screen:draw_text(2, 50, string.format("Game Started: %s", game_started and "YES" or "NO"), 0xffffff00, 0xc0000000)
end

local function on_frame()
  frame_count = frame_count + 1

  find_screen()

  -- 게임 시작 감지 (약 3700프레임)
  if not game_started and frame_count > 3500 then
    local p1_hp = hp(ADDR.P1_HP)
    if p1_hp > 0 then
      game_started = true
      is_demo = false
      print("[TTT] Game started at frame", frame_count)
    end
  end

  -- 데모 판정: P1 HP가 0이고 타이머가 증가하면 데모
  if game_started then
    local p1_hp = hp(ADDR.P1_HP)
    is_demo = (p1_hp == 0)
  end

  simple_bot()
  draw_debug()
end

-- 초기화
init_inputs()

if emu.add_machine_frame_notifier then
  _G.ttt_trace = emu.add_machine_frame_notifier(on_frame)
else
  emu.register_frame_done(on_frame)
end

print("[TTT] Input trace script loaded")
