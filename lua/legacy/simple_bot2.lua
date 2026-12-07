-- simple_bot2.lua: 자동 시작 + 봇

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
  screen:draw_text(50, 100, "BOT v2 (Auto Start)", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 160, is_game and "Status: GAME" or "Status: Starting...",
    is_game and 0x00ff00ff or 0xffff0000, 0xc0000000)

  -- 자동 시작 (이전 메모의 타이밍)
  if not ioport then return end

  local port0 = ioport.ports[":IN0"]
  local port1 = ioport.ports[":IN1"]

  if not port0 or not port1 then return end

  -- 동전 2개 (Coin 1을 2번 누르기)
  local coin1 = port1.fields["Coin 1"]

  if frame == 900 then
    if coin1 then
      coin1:set_value(1)
      print("[BOT] Frame 900: Coin 1 (1/2)")
    end
  elseif frame == 905 then
    if coin1 then coin1:clear_value() end
  elseif frame == 910 then
    if coin1 then
      coin1:set_value(1)
      print("[BOT] Frame 910: Coin 1 (2/2)")
    end
  elseif frame == 915 then
    if coin1 then coin1:clear_value() end
  end

  -- 1P Start
  if frame == 960 then
    local start1p = port0.fields["1 Player Start"]
    if start1p then
      start1p:set_value(1)
      print("[BOT] Frame 960: 1P Start")
    end
  elseif frame == 965 then
    local start1p = port0.fields["1 Player Start"]
    if start1p then start1p:clear_value() end
  end

  -- 게임 중 봇 AI
  if is_game then
    local btn1 = port0.fields["P1 Button 1"]

    if btn1 then
      -- 20프레임 누르고 10프레임 떼기
      local pattern = frame % 30

      if pattern < 20 then
        btn1:set_value(1)
        if pattern == 0 then
          screen:draw_text(50, 180, "ACTION: Attacking!", 0x00ff0000, 0xc0000000)
        end
      else
        btn1:clear_value()
      end
    end

    if frame % 500 == 0 then
      print(string.format("[BOT] Frame %d: P1=%.2f, P2=%.2f", frame, p1_hp, p2_hp))
    end
  else
    screen:draw_text(50, 180, "ACTION: Waiting for game...", 0xffffff00, 0xc0000000)
  end
end

emu.register_frame_done(on_frame)
print("[BOT] Bot v2 loaded (auto-start enabled)")
