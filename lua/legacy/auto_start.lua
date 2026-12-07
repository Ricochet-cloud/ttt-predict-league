-- auto_start.lua: 게임 자동 시작 (반복)

local frame = 0
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ioport = manager.machine.ioport

local function hp(a) return mem:read_u32(a) / 65536 end
local function get_mode() return mem:read_u8(0x354000) end

local game_started_frame = 0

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
    print(string.format("[AUTO] Game started at frame %d! P1=%.2f, P2=%.2f", frame, p1_hp, p2_hp))
  end

  screen:draw_text(50, 100, "AUTO START TEST", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)

  local status_text = "Initializing..."
  local status_color = 0xffff0000

  if is_game then
    status_text = "GAME RUNNING!"
    status_color = 0x00ff00ff
  elseif frame < 1000 then
    status_text = "Inserting coins..."
    status_color = 0xffffff00
  elseif frame < 2000 then
    status_text = "Pressing start..."
    status_color = 0xffffff00
  end

  screen:draw_text(50, 160, status_text, status_color, 0xc0000000)

  if not ioport then return end

  local coin1_port = ioport.ports[":JVS_COIN1"]
  local player1_port = ioport.ports[":JVS_PLAYER1"]

  if not coin1_port or not player1_port then return end

  local coin1_field = coin1_port.fields["Coin 1"]
  local start1p_field = player1_port.fields["1 Player Start"]

  -- 무한 반복: 동전 → 1P Start
  if coin1_field then
    -- 동전을 계속 누르기
    if frame % 100 < 30 then
      coin1_field:set_value(1)
    else
      coin1_field:clear_value()
    end
  end

  if start1p_field then
    -- 시작 버튼도 계속 누르기
    if frame % 100 > 50 and frame % 100 < 70 then
      start1p_field:set_value(1)
    else
      start1p_field:clear_value()
    end
  end

  -- 캐릭터 선택용: 버튼도 계속 누르기 (1P Start 후부터)
  if frame > 1000 and not is_game then
    local btn1_field = player1_port.fields["P1 Button 1"]
    if btn1_field then
      -- 계속 누르기
      if frame % 60 < 30 then
        btn1_field:set_value(1)
      else
        btn1_field:clear_value()
      end
    end
  end

  if frame % 500 == 0 then
    print(string.format("[AUTO] Frame %d: Mode=%02X, P1=%.2f, P2=%.2f", frame, mode, p1_hp, p2_hp))
  end
end

emu.register_frame_done(on_frame)
print("[AUTO] Auto start loaded")
