-- ttt_input_logger.lua: 입력 포트 상태를 파일로 기록
-- 데모와 게임 모드에서 P1 입력이 어떻게 다른지 추적

local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ADDR = {
  P1_HP  = 0x3540B8, P2_HP  = 0x3540BC,
  DEMO_TIMER = 0x2434E0,
}

local frame_count = 0
local log_file = nil
local sample_interval = 10 -- 10프레임마다 로깅
local max_frames = 5000 -- 처음 5000프레임만
local game_started = false
local is_demo = true

local function hp(a) return mem:read_u32(a) / 65536 end
local function demo_timer() return mem:read_u16(ADDR.DEMO_TIMER) end

-- 로그 파일 열기
local function open_log()
  if log_file then return end
  local path = "../_claude/input_log.txt"
  log_file = io.open(path, "w")
  if log_file then
    log_file:write("Frame,Mode,P1_HP,P2_HP,Timer,P1_Up,P1_Down,P1_Left,P1_Right,P1_Btn1,P1_Btn2,P1_Btn3,P1_Btn4\n")
    print("[LOG] 로그 파일 열기:", path)
  else
    print("[LOG] 파일 열기 실패")
  end
end

-- 입력 포트 읽기
local function read_input_state()
  local ioport = manager.machine.ioport
  if not ioport or not ioport.ports then return {} end

  local state = {}
  local port0 = ioport.ports[":IN0"]

  if port0 then
    for field_name, field_obj in pairs(port0.fields) do
      state[field_name] = field_obj:read()
    end
  end

  return state
end

local function on_frame()
  frame_count = frame_count + 1

  if frame_count > max_frames then
    if log_file then
      log_file:close()
      log_file = nil
      print("[LOG] 로깅 완료")
    end
    return
  end

  open_log()

  -- 게임 시작 감지
  if not game_started and frame_count > 3500 then
    local p1_hp = hp(ADDR.P1_HP)
    if p1_hp > 0 then
      game_started = true
      is_demo = false
    end
  end

  if game_started then
    local p1_hp = hp(ADDR.P1_HP)
    is_demo = (p1_hp == 0)
  end

  -- 주기적 로깅
  if frame_count % sample_interval == 0 and log_file then
    local p1_hp = hp(ADDR.P1_HP)
    local p2_hp = hp(ADDR.P2_HP)
    local dtimer = demo_timer()
    local state = read_input_state()

    local mode = is_demo and "DEMO" or "GAME"
    local line = string.format("%d,%s,%.2f,%.2f,%d",
      frame_count, mode, p1_hp, p2_hp, dtimer)

    -- P1 입력 필드들 추가
    for _, field_name in ipairs({"P1 Up", "P1 Down", "P1 Left", "P1 Right",
                                 "P1 Button 1", "P1 Button 2", "P1 Button 3", "P1 Button 4"}) do
      local val = state[field_name] or 0
      line = line .. "," .. val
    end

    log_file:write(line .. "\n")
  end
end

-- 초기화 및 등록
if emu.add_machine_frame_notifier then
  _G.ttt_logger = emu.add_machine_frame_notifier(on_frame)
else
  emu.register_frame_done(on_frame)
end

print("[LOG] Input logger script loaded")
