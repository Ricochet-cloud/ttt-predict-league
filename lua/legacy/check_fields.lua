-- check_fields.lua: 입력 필드 확인 (간단한 버전)

local frame = 0

local function on_frame()
  frame = frame + 1

  if frame ~= 1 then return end

  local ioport = manager.machine.ioport
  if not ioport then
    print("[CHECK] IOPort not available")
    return
  end

  print("\n========== INPUT FIELDS ==========")

  for port_tag, port_obj in pairs(ioport.ports) do
    print("\nPort: " .. port_tag)

    if port_obj.fields then
      for field_name, field_obj in pairs(port_obj.fields) do
        print("  - " .. field_name)
      end
    else
      print("  (no fields)")
    end
  end

  print("\n==================================\n")
end

emu.register_frame_done(on_frame)
print("[CHECK] Field checker loaded - 첫 프레임에 필드 목록 출력됨")
