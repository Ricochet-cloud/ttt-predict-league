-- ttt_hp.lua : 철권태그(tektagtuc1) 체력 표시 테스트
-- 체력 = 32비트 16.16 고정소수점, 가득 찬 값 8.75 (0x0008C000)
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local ADDR = {
  P1_HP  = 0x3540B8, P2_HP  = 0x3540BC,   -- 현재 체력(파란 바)
  P1_RED = 0x3540C8, P2_RED = 0x3540CC,   -- 붉은(회복 가능) 바
}
local function hp(a) return mem:read_u32(a) / 65536 end
local screen; for _, s in pairs(manager.machine.screens) do screen = s break end
local function draw()
  if not screen then return end
  screen:draw_text(2, 40, string.format("P1 %.2f (red %.2f)", hp(ADDR.P1_HP), hp(ADDR.P1_RED)), 0xffffff00, 0xc0000000)
  screen:draw_text(2, 50, string.format("P2 %.2f (red %.2f)", hp(ADDR.P2_HP), hp(ADDR.P2_RED)), 0xffffff00, 0xc0000000)
end
if emu.add_machine_frame_notifier then _G.ttt_sub = emu.add_machine_frame_notifier(draw)
else emu.register_frame_done(draw) end
