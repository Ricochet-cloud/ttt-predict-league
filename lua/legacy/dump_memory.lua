-- dump_memory.lua: 게임 상태를 파일로 저장 및 메모리 덤프
-- 데모와 게임, 여러 모드에서 실행해서 비교하기

local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ADDR = {
  P1_HP  = 0x3540B8,
  P2_HP  = 0x3540BC,
  DEMO_TIMER = 0x2434E0,
}

local frame_count = 0
local game_started = false
local is_demo = true
local dump_done = false
local dump_file = nil

local function hp(a) return mem:read_u32(a) / 65536 end

-- 메모리 덤프 저장
local function save_dump(filename, start_addr, end_addr)
  local path = "../_claude/" .. filename
  local f = io.open(path, "wb")
  if not f then
    print("[DUMP] Failed to open file:", path)
    return
  end

  local size = end_addr - start_addr + 1
  local chunk_size = 4096

  for addr = start_addr, end_addr, chunk_size do
    local to_read = math.min(chunk_size, end_addr - addr + 1)
    for i = 0, to_read - 1 do
      local byte = mem:read_u8(addr + i)
      f:write(string.char(byte))
    end
  end

  f:close()
  print("[DUMP] Saved:", filename, "(" .. size .. " bytes)")
end

local function on_frame()
  frame_count = frame_count + 1

  -- 게임 시작 감지
  if not game_started and frame_count > 3500 then
    local p1_hp = hp(ADDR.P1_HP)
    if p1_hp > 0 then
      game_started = true
      is_demo = false
      print("[DUMP] Game started at frame", frame_count)
    end
  end

  if game_started then
    local p1_hp = hp(ADDR.P1_HP)
    is_demo = (p1_hp == 0)
  end

  -- 주요 프레임에서 메모리 덤프
  local dumps = {
    {frame = 500,  mode = "DEMO_EARLY", demo = true},
    {frame = 2000, mode = "DEMO_MID",   demo = true},
    {frame = 3650, mode = "GAME_START", demo = false},
    {frame = 4000, mode = "GAME_MID",   demo = false},
  }

  for _, dump_info in ipairs(dumps) do
    if frame_count == dump_info.frame and not dump_done then
      -- 체력 근처 메모리 덤프 (0x354000 ~ 0x354400)
      save_dump("mem_0x354000_" .. dump_info.mode .. ".bin", 0x354000, 0x3547FF)

      -- 플레이어 데이터 블록 (추정)
      save_dump("mem_0x354000_full_" .. dump_info.mode .. ".bin", 0x354000, 0x356FFF)

      dump_done = true

      -- 게임 모드 정보 출력
      local p1_hp = hp(ADDR.P1_HP)
      local p2_hp = hp(ADDR.P2_HP)
      print(string.format("[DUMP] Frame %d: Mode=%s, P1_HP=%.2f, P2_HP=%.2f",
        frame_count, dump_info.mode, p1_hp, p2_hp))
    end
  end

  -- 첫 번째 모드 덤프가 완료되면 다음 프레임 대기 준비
  if dump_done and frame_count > (dumps[#dumps].frame + 100) then
    -- 모든 덤프 완료
  end
end

if emu.add_machine_frame_notifier then
  _G.ttt_dump = emu.add_machine_frame_notifier(on_frame)
else
  emu.register_frame_done(on_frame)
end

print("[DUMP] Memory dump script loaded")
