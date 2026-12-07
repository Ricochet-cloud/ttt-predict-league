-- common.lua : 공용 헬퍼 (다른 스크립트에서 dofile로 불러씀)
local M = {}
M.mem = manager.machine.devices[":maincpu"].spaces["program"]

M.ADDR = {
  P1_HP  = 0x3540B8, P2_HP  = 0x3540BC,  -- 화면 체력 (u32, 16.16 고정소수점, 가득=8.75)
  P1_RED = 0x3540C8, P2_RED = 0x3540CC,  -- 붉은(회복 가능) 바
  DEMO_TIMER = 0x2434E0,                 -- (추정) 어트랙트 데모 남은 프레임
}
M.HP_MAX = 8.75

function M.hp(addr) return M.mem:read_u32(addr) / 65536 end

-- 입력 필드
local ports = manager.machine.ioport.ports
function M.field(port, name) return ports[port].fields[name] end

-- 매 프레임 콜백 (MAME 버전별 API 차이 흡수)
function M.on_frame(fn)
  if emu.add_machine_frame_notifier then
    M._subs = M._subs or {}
    M._subs[#M._subs + 1] = emu.add_machine_frame_notifier(fn)
  else
    emu.register_frame_done(fn)
  end
end

-- 버튼을 n프레임 누르고 자동으로 떼기
local held = {}
function M.press(f, n) f:set_value(1); held[f] = n or 4 end
function M.tick_inputs()
  for f, n in pairs(held) do
    if n <= 0 then f:clear_value(); held[f] = nil else held[f] = n - 1 end
  end
end

function M.screen()
  for _, s in pairs(manager.machine.screens) do return s end
end

return M
