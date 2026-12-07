-- auto_loop.lua: 자동 대전 루프 + 결과 기록

local frame = 0
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ioport = manager.machine.ioport

local function hp(a) return mem:read_u32(a) / 65536 end
local function get_mode() return mem:read_u8(0x354000) end

local game_started_frame = 0
local match_count = 0
local p1_wins = 0
local p2_wins = 0
local match_ended = false
local log_file = nil

-- 로그 파일 열기
local function open_log()
  if log_file then return end
  log_file = io.open("match_results.txt", "w")
  if log_file then
    log_file:write("Match Results Log\n")
    log_file:write("=================\n\n")
    print("[LOG] 로그 파일 열기: match_results.txt")
  end
end

local function log_match(match_num, p1_hp, p2_hp, winner)
  if log_file then
    log_file:write(string.format("Match %d: P1=%.2f, P2=%.2f -> Winner: %s\n",
      match_num, p1_hp, p2_hp, winner))
    log_file:flush()
  end
  print(string.format("[LOG] Match %d: Winner=%s", match_num, winner))
end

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
  local mode = get_mode()

  local is_game = (mode == 0xFE or mode == 0x27)  -- 0xFE, 0x27 모두 게임 모드

  open_log()

  -- 게임 시작 감지
  if is_game and game_started_frame == 0 then
    game_started_frame = frame
    match_count = match_count + 1
    match_ended = false
    print(string.format("[LOOP] Match %d started at frame %d", match_count, frame))
  end

  -- 화면 출력
  screen:draw_text(50, 100, "AUTO LOOP", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Match: %d (P1 Wins: %d, P2 Wins: %d)",
    match_count, p1_wins, p2_wins), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 160, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)

  local status = is_game and "GAME" or "STARTING"
  local status_color = is_game and 0x00ff00ff or 0xffffff00
  screen:draw_text(50, 180, "Status: " .. status, status_color, 0xc0000000)

  -- 한 판 끝남 감지 (한쪽 체력 = 0)
  if is_game and game_started_frame > 0 and not match_ended then
    if p1_hp == 0 and p2_hp > 0 then
      match_ended = true
      p2_wins = p2_wins + 1
      log_match(match_count, p1_hp, p2_hp, "P2 (CPU)")
      game_started_frame = 0
      print(string.format("[LOOP] Match %d ended: P2 WIN", match_count))
    elseif p2_hp == 0 and p1_hp > 0 then
      match_ended = true
      p1_wins = p1_wins + 1
      log_match(match_count, p1_hp, p2_hp, "P1")
      game_started_frame = 0
      print(string.format("[LOOP] Match %d ended: P1 WIN", match_count))
    end
  end

  if not ioport then return end

  local coin1_port = ioport.ports[":JVS_COIN1"]
  local player1_port = ioport.ports[":JVS_PLAYER1"]

  if not coin1_port or not player1_port then return end

  local coin1_field = coin1_port.fields["Coin 1"]
  local start1p_field = player1_port.fields["1 Player Start"]
  local btn1_field = player1_port.fields["P1 Button 1"]

  -- 자동 시작: 동전과 1P Start 계속 입력
  if coin1_field then
    if frame % 100 < 30 then
      coin1_field:set_value(1)
    else
      coin1_field:clear_value()
    end
  end

  if start1p_field then
    if frame % 100 > 50 and frame % 100 < 70 then
      start1p_field:set_value(1)
    else
      start1p_field:clear_value()
    end
  end

  -- 캐릭터 선택용 버튼
  if frame > 1000 and not is_game and btn1_field then
    if frame % 60 < 30 then
      btn1_field:set_value(1)
    else
      btn1_field:clear_value()
    end
  end

  -- 게임 중 자동 공격
  if is_game and game_started_frame > 0 and btn1_field then
    local pattern = frame % 30
    if pattern < 20 then
      btn1_field:set_value(1)
    else
      btn1_field:clear_value()
    end
  end

  -- 로깅
  if frame % 500 == 0 then
    print(string.format("[LOOP] Frame %d: P1=%.2f, P2=%.2f, Matches=%d (P1:%d, P2:%d)",
      frame, p1_hp, p2_hp, match_count, p1_wins, p2_wins))
  end
end

emu.register_frame_done(on_frame)
print("[LOOP] Auto loop loaded - 대전 자동 반복 중")
