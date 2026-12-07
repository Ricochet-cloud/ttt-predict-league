-- simple_bot_debug.lua: 디버깅 버전

local frame = 0
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ioport = manager.machine.ioport

local function hp(a) return mem:read_u32(a) / 65536 end
local function get_mode() return mem:read_u8(0x354000) end

local game_started_frame = 0
local button_pressed_count = 0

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

  local is_game = (mode == 0xFE)

  if is_game and game_started_frame == 0 then
    game_started_frame = frame
    print(string.format("[DEBUG] Game started at frame %d", frame))
  end

  -- 화면 출력
  screen:draw_text(50, 100, "BOT DEBUG", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 160, is_game and "Status: GAME" or "Status: Starting...",
    is_game and 0x00ff00ff or 0xffff0000, 0xc0000000)

  if not ioport then
    screen:draw_text(50, 180, "ERROR: IOPort not available", 0xff0000ff, 0xc0000000)
    return
  end

  local coin1_port = ioport.ports[":JVS_COIN1"]
  local player1_port = ioport.ports[":JVS_PLAYER1"]

  if not coin1_port or not player1_port then
    screen:draw_text(50, 180, "ERROR: Ports not found", 0xff0000ff, 0xc0000000)
    return
  end

  local coin1_field = coin1_port.fields["Coin 1"]
  local start1p_field = player1_port.fields["1 Player Start"]
  local btn1_field = player1_port.fields["P1 Button 1"]

  -- 동전
  if frame == 500 then
    if coin1_field then coin1_field:set_value(1) end
  elseif frame == 530 then
    if coin1_field then coin1_field:clear_value() end
  elseif frame == 560 then
    if coin1_field then coin1_field:set_value(1) end
  elseif frame == 590 then
    if coin1_field then coin1_field:clear_value() end
  end

  -- 1P Start
  if frame == 700 then
    if start1p_field then start1p_field:set_value(1) end
  elseif frame == 730 then
    if start1p_field then start1p_field:clear_value() end
  end

  -- 게임 중 버튼 테스트
  if is_game then
    if not btn1_field then
      screen:draw_text(50, 180, "ERROR: Button field not found!", 0xff0000ff, 0xc0000000)
      return
    end

    -- 단순하게: 계속 누르기
    if frame > game_started_frame + 50 and frame < game_started_frame + 150 then
      btn1_field:set_value(1)
      button_pressed_count = button_pressed_count + 1
      screen:draw_text(50, 180, "ACTION: Button PRESSED (test)", 0x00ff0000, 0xc0000000)
    else
      btn1_field:clear_value()
    end

    if frame == game_started_frame + 100 then
      print(string.format("[DEBUG] Button pressed %d times, P1=%.2f, P2=%.2f",
        button_pressed_count, p1_hp, p2_hp))
    end
  else
    screen:draw_text(50, 180, "STATUS: Waiting for game...", 0xffffff00, 0xc0000000)
  end

  -- 로깅
  if frame % 500 == 0 then
    print(string.format("[DEBUG] Frame %d: Mode=%02X, P1=%.2f, P2=%.2f, GameStarted=%s",
      frame, mode, p1_hp, p2_hp, game_started_frame > 0 and "YES" or "NO"))
  end
end

emu.register_frame_done(on_frame)
print("[DEBUG] Debug bot loaded")
