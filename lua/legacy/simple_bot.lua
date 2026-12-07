-- simple_bot.lua: 간단한 1P 봇
-- 게임 모드 감지 + 프레임 패턴 공격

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
  local is_demo = (mode == 0x00)

  -- 화면 출력
  screen:draw_text(50, 100, "SIMPLE BOT v1", 0xffffff00, 0xc0000000)
  screen:draw_text(50, 120, string.format("Frame: %d", frame), 0xffffff00, 0xc0000000)
  screen:draw_text(50, 140, string.format("P1 HP: %.2f | P2 HP: %.2f", p1_hp, p2_hp), 0xffffff00, 0xc0000000)

  local mode_text = is_game and "GAME" or (is_demo and "DEMO" or "UNKNOWN")
  local mode_color = is_game and 0x00ff00ff or 0xffff0000
  screen:draw_text(50, 160, "Mode: " .. mode_text, mode_color, 0xc0000000)

  -- 봇 AI: 게임 중이면 계속 공격
  if is_game and ioport and ioport.ports[":IN0"] then
    local btn1 = ioport.ports[":IN0"].fields["P1 Button 1"]
    local btn2 = ioport.ports[":IN0"].fields["P1 Button 2"]

    if btn1 then
      -- 패턴: 20프레임 누르고 10프레임 떼기
      local pattern = frame % 30

      if pattern < 20 then
        btn1:set_value(1)
        screen:draw_text(50, 180, "ACTION: Button 1 PRESSED", 0x00ff0000, 0xc0000000)
      else
        btn1:clear_value()
        screen:draw_text(50, 180, "ACTION: Button 1 released", 0xffffff00, 0xc0000000)
      end
    end
  else
    -- 데모 모드에서는 아무것도 하지 않음
    screen:draw_text(50, 180, "ACTION: Idle (demo mode)", 0xffff0000, 0xc0000000)
  end

  -- 로깅
  if frame % 500 == 0 and is_game then
    print(string.format("[BOT] Frame %4d: P1=%.2f, P2=%.2f (Game running)", frame, p1_hp, p2_hp))
  end
end

emu.register_frame_done(on_frame)
print("[BOT] Simple bot loaded!")
