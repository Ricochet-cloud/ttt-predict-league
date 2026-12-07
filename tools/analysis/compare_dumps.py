#!/usr/bin/env python3
"""
compare_dumps.py: 메모리 덤프 비교
데모와 게임 모드 간의 메모리 차이를 분석
"""

import os

def compare_files(file1, file2, label1, label2, start_addr=0x354000):
    """두 덤프 파일 비교"""
    if not os.path.exists(file1) or not os.path.exists(file2):
        print(f"❌ 파일 없음: {file1} 또는 {file2}")
        return

    with open(file1, 'rb') as f:
        data1 = f.read()
    with open(file2, 'rb') as f:
        data2 = f.read()

    if len(data1) != len(data2):
        print(f"⚠️ 파일 크기 다름: {len(data1)} vs {len(data2)}")
        return

    differences = []
    for offset, (byte1, byte2) in enumerate(zip(data1, data2)):
        if byte1 != byte2:
            addr = start_addr + offset
            differences.append((addr, byte1, byte2))

    print(f"\n{'='*70}")
    print(f"📊 비교: {label1} vs {label2}")
    print(f"{'='*70}")
    print(f"파일 크기: {len(data1)} 바이트")
    print(f"차이점: {len(differences)} 개 위치")

    if not differences:
        print("⚠️ 차이점이 없습니다!")
        return

    # 처음 30개 차이점 출력
    print(f"\n처음 30개 차이점:")
    for i, (addr, byte1, byte2) in enumerate(differences[:30]):
        print(f"  0x{addr:06X}: {byte1:02X} → {byte2:02X}")

    if len(differences) > 30:
        print(f"  ... 그 외 {len(differences) - 30} 개\n")

    # 연속된 블록 찾기
    print(f"연속된 차이 범위 (큰 순):")
    blocks = []
    start = None
    prev_addr = None

    for addr, _, _ in differences:
        if start is None:
            start = addr
        elif addr != prev_addr + 1:
            blocks.append((start, prev_addr))
            start = addr
        prev_addr = addr

    if start is not None:
        blocks.append((start, prev_addr))

    blocks.sort(key=lambda b: b[1] - b[0], reverse=True)

    for start_addr, end_addr in blocks[:15]:
        size = end_addr - start_addr + 1
        print(f"  0x{start_addr:06X} ~ 0x{end_addr:06X} ({size:4d} 바이트)")

    # 가장 큰 블록의 값들도 상세히 출력
    if blocks:
        biggest = blocks[0]
        print(f"\n가장 큰 차이 블록 상세 (0x{biggest[0]:06X} ~ 0x{biggest[1]:06X}):")
        count = 0
        for addr, byte1, byte2 in differences:
            if biggest[0] <= addr <= biggest[1]:
                print(f"  0x{addr:06X}: {byte1:02X} → {byte2:02X}")
                count += 1
                if count >= 20:
                    print(f"  ... ({biggest[1] - biggest[0] + 1 - count} 더 있음)")
                    break

    return differences

def main():
    print("🔍 메모리 덤프 비교 분석\n")

    # 파일 존재 확인
    files = ["DEMO_EARLY.bin", "DEMO_MID.bin", "GAME_START.bin", "GAME_MID.bin"]
    print("파일 상태:")
    for f in files:
        exists = "✓" if os.path.exists(f) else "✗"
        print(f"  {exists} {f}")

    print("\n" + "="*70)
    print("주요 비교: 데모 vs 게임")
    print("="*70)

    # 1. DEMO_MID vs GAME_START (가장 중요)
    diff1 = compare_files("DEMO_MID.bin", "GAME_START.bin", "DEMO_MID", "GAME_START")

    # 2. DEMO_EARLY vs DEMO_MID (데모 내 변화)
    print("\n")
    diff2 = compare_files("DEMO_EARLY.bin", "DEMO_MID.bin", "DEMO_EARLY", "DEMO_MID")

    # 3. GAME_START vs GAME_MID (게임 중 변화)
    print("\n")
    diff3 = compare_files("GAME_START.bin", "GAME_MID.bin", "GAME_START", "GAME_MID")

    # 분석
    print("\n" + "="*70)
    print("📈 분석 결과")
    print("="*70)

    if diff1:
        # DEMO와 GAME의 차이가 적으면 그곳이 중요한 플래그일 가능성 높음
        print(f"\n✓ DEMO_MID vs GAME_START 차이점: {len(diff1)} 개")
        if len(diff1) < 50:
            print("  → 차이점이 적으므로 특정 플래그들만 변경됨")
            print("  → 이 주소들이 게임 모드 플래그일 가능성 높음!")
        elif len(diff1) < 500:
            print("  → 중간 정도의 차이")
        else:
            print("  → 많은 메모리 영역이 변함")

    if diff2 and len(diff2) < len(diff1) // 2:
        print(f"\n✓ DEMO 내 변화 ({len(diff2)} 개)가 적으므로 데모는 상태가 비슷함")

    if diff3:
        print(f"\n✓ 게임 중 변화: {len(diff3)} 개 (체력, 위치 등이 계속 변함)")

if __name__ == "__main__":
    main()
