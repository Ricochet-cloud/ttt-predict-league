-- simple_bot3.lua: JVS 포트 사용 + 자동 시작 + 봇

local frame = 0
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ioport = manager.machine.ioport

local function hp(a) return mem:read_u32(a) / 65536 end
local function get_mode() return mem:read_u8(0x354000) end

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

  -- 화면 출력
  screen:draw_text(50, 100, "BOT v3 (JVS Ports)", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 160, is_game and "Status: GAME" or "Status: Starting...",
    is_game and 0x00ff00ff or 0xffff0000, 0xc0000000)

  if not ioport then return end

  -- JVS 포트 접근
  local coin1_port = ioport.ports[":JVS_COIN1"]
  local player1_port = ioport.ports[":JVS_PLAYER1"]

  if not coin1_port or not player1_port then
    print("[BOT] ERROR: JVS ports not found")
    return
  end

  -- 동전 2개 (Coin 1을 2번)
  local coin1_field = coin1_port.fields["Coin 1"]

  if frame == 500 then
    if coin1_field then
      coin1_field:set_value(1)
      print("[BOT] Frame 500: Coin 1 (1/2)")
      screen:draw_text(50, 180, "ACTION: Coin 1 inserted (1/2)", 0x0000ffff, 0xc0000000)
    end
  elseif frame == 530 then
    if coin1_field then coin1_field:clear_value() end
  elseif frame == 560 then
    if coin1_field then
      coin1_field:set_value(1)
      print("[BOT] Frame 560: Coin 1 (2/2)")
      screen:draw_text(50, 180, "ACTION: Coin 1 inserted (2/2)", 0x0000ffff, 0xc0000000)
    end
  elseif frame == 590 then
    if coin1_field then coin1_field:clear_value() end
  end

  -- 1P Start
  local start1p_field = player1_port.fields["1 Player Start"]

  if frame == 700 then
    if start1p_field then
      start1p_field:set_value(1)
      print("[BOT] Frame 700: 1P Start")
      screen:draw_text(50, 180, "ACTION: 1P Start pressed", 0x00ff00ff, 0xc0000000)
    end
  elseif frame == 730 then
    if start1p_field then start1p_field:clear_value() end
  end

  -- 게임 중 봇 AI
  local btn1_field = player1_port.fields["P1 Button 1"]

  if is_game and btn1_field then
    -- 20프레임 누르고 10프레임 떼기
    local pattern = frame % 30

    if pattern < 20 then
      btn1_field:set_value(1)
      if pattern == 0 then
        screen:draw_text(50, 200, "ACTION: Attacking!", 0x00ff0000, 0xc0000000)
      end
    else
      btn1_field:clear_value()
    end

    if frame % 500 == 0 then
      print(string.format("[BOT] Frame %d: P1=%.2f, P2=%.2f", frame, p1_hp, p2_hp))
    end
  elseif frame < 500 then
    screen:draw_text(50, 200, "ACTION: Initializing...", 0xffffff00, 0xc0000000)
  end
end

emu.register_frame_done(on_frame)
print("[BOT] Bot v3 loaded (JVS ports)")
