-- ttt_find_mode_flag.lua: 게임 모드 플래그 찾기 (데모 vs 게임, 1P vs CPU)
-- 체력 주소(0x3540B8) 근처를 탐색하여 패턴 찾기

local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ADDR = {
  P1_HP  = 0x3540B8,
  P2_HP  = 0x3540BC,
}

local frame_count = 0
local log_file = nil
local search_start = 0x354000  -- P1 HP 근처
local search_end   = 0x354200
local game_started = false
local is_demo = true

local function hp(a) return mem:read_u32(a) / 65536 end

-- 로그 파일
local function open_log()
  if log_file then return end
  local path = "../_claude/mode_flag_log.txt"
  log_file = io.open(path, "w")
  if log_file then
    log_file:write("Mode,Frame,Address(Hex),Byte,U16,U32\n")
    print("[MODE_FLAG] 로그 파일:", path)
  end
end

local function log_region(mode, frame)
  if not log_file then return end

  for addr = search_start, search_end, 4 do
    local b1 = mem:read_u8(addr)
    local u16 = mem:read_u16(addr)
    local u32 = mem:read_u32(addr)

    -- 0이 아닌 값만 로깅
    if b1 ~= 0 or u16 ~= 0 or u32 ~= 0 then
      log_file:write(string.format("%s,%d,0x%06X,%02X,%04X,%08X\n",
        mode, frame, addr, b1, u16, u32))
    end
  end
end

local function on_frame()
  frame_count = frame_count + 1
  open_log()

  -- 게임 시작 감지 (~3700프레임)
  if not game_started and frame_count > 3500 then
    local p1_hp = hp(ADDR.P1_HP)
    if p1_hp > 0 then
      game_started = true
      is_demo = false

      log_file:write("\n--- GAME STARTED at frame " .. frame_count .. " ---\n")
      log_region("GAME_START", frame_count)
    end
  end

  -- 데모/게임 모드 판정
  if game_started then
    local p1_hp = hp(ADDR.P1_HP)
    is_demo = (p1_hp == 0)
  end

  -- 주요 프레임에서 로깅
  local log_frames = {
    100,   -- 초반 데모
    1000,  -- 중반 데모
    3650,  -- 게임 시작 직전
    3750,  -- 게임 시작 후
    4000,  -- 게임 진행 중
  }

  for _, lf in ipairs(log_frames) do
    if frame_count == lf then
      local mode = is_demo and "DEMO" or "GAME"
      log_file:write("\n--- " .. mode .. " at frame " .. frame_count .. " ---\n")
      log_region(mode, frame_count)
      log_file:flush()
    end
  end

  -- 5000프레임 후 종료
  if frame_count == 5000 then
    if log_file then
      log_file:close()
      log_file = nil
      print("[MODE_FLAG] 로깅 완료")
    end
  end
end

if emu.add_machine_frame_notifier then
  _G.ttt_mode_flag = emu.add_machine_frame_notifier(on_frame)
else
  emu.register_frame_done(on_frame)
end

print("[MODE_FLAG] Mode flag search script loaded")
