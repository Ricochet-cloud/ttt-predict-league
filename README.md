# ttt-predict-league

철권태그(Tekken Tag Tournament, MAME 롬셋 `tektagtuc1`)에서 **양쪽을 모두 게임 내장 CPU AI로 싸우게 하고**, 랜덤 팀으로 대전을 반복하면서 결과를 기록하는 예측 리그용 도구 모음이에요.

- MAME 0.289 기준, Lua 스크립트는 0.289 API로 작성
- 사람이 플레이하거나 화면을 볼 필요 없이 창 없이(headless) 실행 가능
- 롬과 MAME 본체는 이 저장소에 포함하지 않아요. 직접 준비해야 해요.

## 폴더 구성

| 경로 | 내용 |
|---|---|
| `lua/cpuai/league.lua` | **리그 본체.** 2P 대전 시작, 균등 랜덤 팀 선택(커서를 목표 캐릭터까지 직접 이동), CPU vs CPU 대전, 결과 CSV 기록, 리셋 후 반복 |
| `lua/cpuai/run_league.ps1` | 밤새 돌리기 실행기 (여러 인스턴스, 자동 재시작, 절전 방지) |
| `lua/cpuai/map_grid.lua`, `unlock_check.lua` | 숨김 캐릭터 해금 후 선택 화면 커서 이동 그래프 탐색 (작업 중) |
| `lua/cpuai/scan_grid.lua`, `cursor_probe.lua`, `force_test.lua` | 선택 화면 배치와 커서 주소를 찾을 때 쓴 스크립트 |
| `lua/cpuai/cpu_vs_cpu.lua` | 양쪽 CPU로 계속 대전만 하는 단순 버전 (`TTT_VS=1`이면 2P 대전) |
| `lua/cpuai/dumper.lua`, `probe.lua`, `select_probe.lua`, `test_poke.lua` | 주소를 찾을 때 쓴 덤프/검증 스크립트 |
| `lua/cpuai/run_*.ps1` | 여러 MAME를 병렬로 돌리는 실행 도우미 |
| `tools/analysis/*.py` | 메모리 덤프 비교 분석 (numpy 필요) |
| `lua/legacy/` | 초기 실험 스크립트 (기록용, 일부 판정이 틀림) |
| `docs/devlog/` | 날짜별 개발 일지 |

## 실행 방법 (PowerShell)

1. MAME 0.289를 `mame0289` 폴더에 두고, `mame0289\roms\tektagt.zip`을 준비해요.
2. 이 저장소의 `lua\cpuai` 폴더를 `mame0289\lua\cpuai`로 복사해요. (스크립트가 결과 파일을 `lua/cpuai/` 아래에 써요.)

```powershell
Copy-Item -Recurse -Force .\ttt-predict-league\lua\cpuai .\mame0289\lua\
```

3. `mame0289` 폴더에서 리그를 실행해요. 아래는 50경기 후 자동 종료예요.

```powershell
cd .\mame0289
$env:TTT_MATCHES="50"; .\mame.exe tektagtuc1 -rompath roms -video none -sound none -nothrottle -skip_gameinfo -autoboot_script lua/cpuai/league.lua
```

- 결과: `mame0289\lua\cpuai\league_results.csv` (시간, 경기 번호, 양 팀, 승자, 라운드 스코어, 프레임 수)
- 진행 로그: `mame0289\lua\cpuai\league_log.txt`
- 같은 CSV에 계속 이어서 쌓여요. 경기 번호도 이어져요.
- 화면으로 보고 싶으면 `-video none -sound none`을 빼고 `-window`를 붙여요.

### 관리 툴 (`league_manager.py`)

명령어 대신 브라우저 화면에서 리그를 켜고 끄고, 결과를 봐요. Python만 있으면 되고 따로 설치할 건 없어요.

```powershell
python .\mame0289\lua\cpuai\league_manager.py
```

- 브라우저에 `http://127.0.0.1:8765`가 열려요 (내 PC에서만 접속 가능).
- 고속(MAME 개수, 시간) / 보기 모드(시간) 시작, CPU 난이도 선택, 모두 중지
- 기록된 경기 수, 최근 경기 15개, 1P/2P 승률, 캐릭터별·팀별 승률 (난이도별로 걸러 보기, 팀은 최소 경기 수 지정). 10초마다 새로 고침
- 툴 창을 닫아도 돌던 리그는 계속 돌아요. 다시 켜면 상태를 이어서 보여줘요.
- 중지는 `lua\cpuai\data\STOP` 파일을 만드는 방식이라, 명령어로 시작한 리그도 멈출 수 있어요.

### 밤새 돌리기 (`run_league.ps1`)

MAME 여러 개를 동시에 돌리고, 꺼지면 다시 켜고, 실행하는 동안 PC가 절전으로 들어가지 않게 해요 (설정은 바꾸지 않고, 스크립트가 끝나면 원래대로 돌아가요).

```powershell
powershell -ExecutionPolicy Bypass -File .\mame0289\lua\cpuai\run_league.ps1 -Instances 2 -Hours 8
```

- CPU 난이도는 항상 **EX SUPER HARD**(서비스 메뉴 9단계 중 최고)로 고정해요. 결과 CSV의 `level` 열에 기록돼요. 세이브 설정을 그대로 쓰려면 `-Level keep`.
- 숨김 캐릭터: `mame0289\nvram\tektagt.nv`(해금된 세이브)가 있으면 인스턴스마다 사본을 만들어 쓰고, 33명 전원에서 뽑아요. 원본 세이브는 건드리지 않아요. 다른 세이브를 쓰려면 `-Save 경로`.
- 결과: `mame0289\lua\cpuai\data\results_i1.csv`, `results_i2.csv` … (인스턴스별로 따로 쌓임). 끝나면 `league_all.csv`로 합쳐져요.
- 중간에 창을 닫거나 Ctrl+C로 멈춰도 그때까지 끝난 경기는 남아 있고, 다시 실행하면 이어서 쌓여요.
- 인스턴스 1개당 경기 하나에 약 3분. 2개면 시간당 약 40경기예요.
- 집계: `python ..\ttt-predict-league\tools\analysis\summarize_league.py` (`mame0289` 폴더에서 실행) → 1P/2P 승률, 캐릭터별 승률, 팀별 승률

### 보기 모드 (`-Watch`)

창을 띄우고 정상 속도·소리로 MAME 1개만 돌려요. 직접 보거나 OBS로 송출할 때 써요. 결과는 `data\results_watch.csv`에 따로 쌓여요.

```powershell
powershell -ExecutionPolicy Bypass -File .\mame0289\lua\cpuai\run_league.ps1 -Watch -Hours 2
```

- 정상 속도라 경기 하나에 약 2~3분이에요.
- 밤새 돌리기(고속)와 동시에 켜도 결과 파일이 섞이지 않아요.

### 환경 변수

| 변수 | 기본값 | 설명 |
|---|---|---|
| `TTT_MATCHES` | 0 (무한) | N경기 후 종료 |
| `TTT_WIN` | 2 | 이겨야 하는 라운드 수 |
| `TTT_SEED` | 현재 시각 | 랜덤 시드 |
| `TTT_FIXED` | 없음 | 팀 고정 테스트용. `"P1선봉,P1후발,P2선봉,P2후발;..."` 경기 순서대로 ID 지정 |
| `TTT_LEVEL` | 8 | CPU 난이도 0~8 (0 EASY, 1 MEDIUM, 2 HARD, 3 VERY HARD, 4 ULTRA HARD, 5 ULTRA HARD1, 6 ULTRA HARD2, 7 SUPER HARD, 8 EX SUPER HARD). `keep`이면 세이브 설정 그대로 |
| `TTT_HIDDEN` | 1 | `0`이면 기본 20명만 뽑음 (해금 안 된 세이브일 때) |
| `TTT_SNAP` | 없음 | `1`이면 라운드가 끝날 때마다 스크린샷 |
| `TTT_OUT`, `TTT_CSV` | `lua/cpuai/...` | 로그/결과 파일 경로 |

## 확인된 메모리 주소 (tektagtuc1)

| 주소 | 크기 | 의미 |
|---|---|---|
| `0x243C08` | u8 | **1이면 게임 내장 CPU AI가 조작** (데모 1, 실제 플레이 0). 코인 넣기 전부터 계속 써야 하고, 라운드 중간에 바꾸면 다음 라운드부터 적용 |
| `0x2434D0` / `0x2434D2` | u16 | P1 팀 선봉 / 후발 캐릭터 ID (결과 읽기 전용. 써도 실제 캐릭터는 안 바뀜) |
| `0x2434D4` / `0x2434D6` | u16 | P2 팀 선봉 / 후발 캐릭터 ID (읽기 전용) |
| `0x304709` / `0x30471D` | u8 | 선택 화면에서 P1 / P2 커서가 가리키는 캐릭터 ID (두 번째 선택까지 유효) |
| `0x243C28` / `0x243C2C` | u8 | P1 / P2 라운드 승수 |
| `0x24356E` | u8 | CPU 난이도 (게임이 쓰는 값, 0~8). 세이브(nvram) 오프셋 `0x2B3`, 서비스 메뉴가 고치는 사본은 `0x3A66BB` |
| `0x2434E0` | u16 | 라운드 타이머 (대전 중 4260부터 감소) |
| `0x3540B8` / `0x3540BC` | u32 (/65536) | P1 / P2 **현재 나와 있는 캐릭터**의 체력 (태그하면 바뀜) |
| ~~`0x354000`~~ | | 모드 플래그 아님 (데모 중에도 계속 바뀜) |

### 캐릭터 ID와 선택 화면 배치 (2P 대전, 해금 세이브 기준 33칸 + 버튼으로 고르는 4명 = 37명)

| 줄 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 (숨김) | | ? | 28 Kunimitsu | 19 Kazuya | 31 Bruce | 11 Kuma | 21 Jack-2 | 25 Lee | ? | |
| 1 | 32 Baek | 23 Michelle | 26 Armor King | 16 Gun Jack | 18 Anna | 12 Bryan | 13 Heihachi | 27 Ganryu | 10 Julia | 30 Jun |
| 2 | 7 Xiaoyu | 4 Yoshimitsu | 5 Nina | 1 Law | 6 Hwoarang | 8 Eddy | 0 Paul | 3 King | 2 Lei | 9 Jin |
| 3 (숨김) | | | 24 Wang | 22 P.Jack | 29 Devil | 20 True Ogre | 14 Ogre | 17 Roger | 37 Tetsujin | |

- 1, 2줄은 좌우 끝에서 반대쪽으로 넘어가요. 0, 3줄은 해금해야 생기고, 리그는 이 줄에서 좌우로 넘기지 않아요.
- 0줄의 "?" 칸은 랜덤 선택이라 커서를 올리면 ID 값이 계속 바뀌어요. 리그는 이 칸으로 가지 않아요.
- Tetsujin은 화면에 칸이 안 보이는 3줄 9번째 자리예요 (Roger에서 오른쪽). 선택 화면 ID는 37인데 팀 슬롯(`0x2434D0`…)에는 **15**로 기록돼요.
- P1 커서는 Xiaoyu, P2 커서는 Jin에서 시작해요.
- 같은 칸이라도 고를 때 누르는 버튼에 따라 다른 캐릭터가 나와요: **Roger + 4번 = Alex, Eddy + 3번 = Tiger, Devil + 3번 = Angel, Kuma + 4번 = Panda**. 나머지 버튼은 의상만 달라요. 팀 슬롯 ID는 같아서, 리그는 누른 버튼으로 이름을 기록해요.
- 리그는 이 4명도 따로 뽑고(총 37명 균등), 다른 캐릭터는 의상 버튼을 랜덤으로 눌러요.
- 해금 전에는 1, 2줄만 있고 윗줄 순서가 한 칸 밀려 있어요 (Michelle부터 시작, Baek이 맨 끝). 리그는 매번 커서 아래 캐릭터를 다시 읽으면서 움직이지만, 해금 전 세이브(`TTT_HIDDEN=0`)로는 아직 테스트하지 않았어요.

입력 포트: `:JVS_COIN1` "Coin 1", `:JVS_PLAYER1` / `:JVS_PLAYER2` ("1 Player Start", "2 Players Start", "P1 Button 1"…). 코인 2개 = 1크레딧.

## 출처

- CPU 조작 주소: mamecheat 포럼 "[tektagt] Select Player Type" — https://www.mamecheat.co.uk/forums/viewtopic.php?t=13152
- 나머지 주소: 메모리 덤프 비교와 자동 스크린샷으로 직접 확인 (`docs/devlog/2026-12-07.md`)
