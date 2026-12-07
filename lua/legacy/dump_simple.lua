-- dump_simple.lua: 간단한 메모리 덤프
-- 세이브스테이트를 사용하는 방법 대신, 중요 주소만 로깅

local frame = 0
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local log_file = nil

local function hp(a) return mem:read_u32(a) / 65536 end

local function write_log(text)
  if log_file then
    log_file:write(text .. "\n")
    log_file:flush()
  end
end

local function open_log()
  if log_file then return end
  log_file = io.open("log.txt", "w")
  if log_file then
    print("[DUMP] Log file opened: log.txt")
  end
end

local function dump_region(label, start_addr, end_addr)
  local path = label .. ".bin"
  local f = io.open(path, "wb")
  if not f then
    print("[DUMP] Failed to open " .. path)
    return
  end

  for addr = start_addr, end_addr do
    local byte = mem:read_u8(addr)
    f:write(string.char(byte))
  end

  f:close()
  print("[DUMP] Saved: " .. path)
  write_log("[DUMP] Saved: " .. path)
end

local function on_frame()
  frame = frame + 1

  open_log()

  local p1_hp = hp(0x3540B8)
  local p2_hp = hp(0x3540BC)

  -- 주요 프레임에서 덤프
  if frame == 500 then
    write_log("Frame 500: DEMO_EARLY - P1=" .. string.format("%.2f", p1_hp) .. ", P2=" .. string.format("%.2f", p2_hp))
    dump_region("DEMO_EARLY", 0x354000, 0x3547FF)
  elseif frame == 2000 then
    write_log("Frame 2000: DEMO_MID - P1=" .. string.format("%.2f", p1_hp) .. ", P2=" .. string.format("%.2f", p2_hp))
    dump_region("DEMO_MID", 0x354000, 0x3547FF)
  elseif frame == 3650 then
    write_log("Frame 3650: GAME_START - P1=" .. string.format("%.2f", p1_hp) .. ", P2=" .. string.format("%.2f", p2_hp))
    dump_region("GAME_START", 0x354000, 0x3547FF)
  elseif frame == 4000 then
    write_log("Frame 4000: GAME_MID - P1=" .. string.format("%.2f", p1_hp) .. ", P2=" .. string.format("%.2f", p2_hp))
    dump_region("GAME_MID", 0x354000, 0x3547FF)

    if log_file then
      log_file:close()
      log_file = nil
      print("[DUMP] Complete!")
    end
  end
end

emu.register_frame_done(on_frame)
print("[DUMP] Simple dump script loaded")
