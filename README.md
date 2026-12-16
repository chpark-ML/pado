# Pado

macOS 메뉴바와 Windows 시스템 트레이에서 [12가지 타건음](#소리-비교)과 [마우스·트랙패드 소리](#트랙패드와-마우스-소리)를 재생합니다. 패널을 숨겨도 다른 앱에서 타이핑하거나 클릭하고 스크롤할 때 소리가 납니다.

[12가지 타건음 비교하기 · WAV, 24초](https://github.com/chpark-ML/pado/raw/refs/heads/main/Pado-demo.wav)

| macOS | Windows |
| --- | --- |
| <img src="Pado.png" alt="Pado 메뉴바 패널" width="325"> | <img src="Windows/Preview.png" alt="Pado 시스템 트레이 패널" width="334"> |

## 설치

**업데이트 전에는 Pado를 종료하세요.** 기존 음량과 선택한 카드 위치를 유지합니다. 1.5.0에서 셋째 줄을 선택했다면 같은 위치의 새 음색으로 바뀝니다. 두 설치 스크립트는 관리자 권한 없이 [1.6.0 릴리스](https://github.com/chpark-ML/pado/releases/tag/v1.6.0) 파일을 내려받고 SHA-256을 대조한 뒤 설치합니다. macOS는 로컬 서명이며 공증되지 않았고 Windows 실행 파일은 서명되지 않았습니다. 실행 전에 [macOS 스크립트](install.sh)와 [Windows 스크립트](install.ps1)를 확인할 수 있습니다.

### macOS 14 이상 · Apple Silicon 및 Intel

터미널에서 한 줄을 실행하면 `~/Applications/Pado.app`에 설치하고 앱을 엽니다. Xcode나 개발자 계정은 필요하지 않습니다.

```sh
curl -fsSL https://github.com/chpark-ML/pado/releases/latest/download/install.sh | bash
```

다른 앱에서 타건음을 들으려면 **입력 모니터링**을 허용하세요. Pado 안에서만 미리 듣는 데는 권한이 필요하지 않습니다. 업데이트 후 다른 앱에서 소리가 나지 않으면 [입력 모니터링 권한 복구 방법](#macos에서-입력-모니터링-권한-복구)을 확인하세요. [macOS ZIP 직접 받기](https://github.com/chpark-ML/pado/releases/download/v1.6.0/Pado-macOS.zip)

### Windows 10 · 11 x64

PowerShell에서 실행하면 `%LOCALAPPDATA%\Programs\Pado`에 설치되고 시작 메뉴에 등록됩니다.

```powershell
curl.exe -fsSL https://github.com/chpark-ML/pado/releases/latest/download/install.ps1 | Out-String | Invoke-Expression
```

[Windows ZIP 직접 받기](https://github.com/chpark-ML/pado/releases/download/v1.6.0/Pado-Windows-x64.zip)로 설치 없이 실행할 수도 있습니다. 압축을 풀고 `Pado.exe`를 여세요.

- ‘−’ 또는 Esc로 창을 숨깁니다. 시스템 트레이의 Pado 아이콘을 클릭하면 다시 열립니다.
- 설정 또는 트레이 우클릭 메뉴에서 **백그라운드에서 재생**을 변경합니다. Shift, Ctrl, Alt, Windows 키도 소리가 납니다. 완전히 닫으려면 **종료**를 선택합니다.
- Windows에서는 Python 3와 64비트 MinGW-w64의 `gcc`, `g++`, `windres`가 PATH에 있을 때 저장소 루트에서 `python Windows/build.py --test`로 빌드합니다. 결과물은 `dist/Pado-Windows-x64.zip`입니다.
- macOS에서 교차 컴파일하려면 `python3 Windows/build.py --llvm-bin /path/to/llvm-mingw/bin`을 사용합니다.

## 트랙패드와 마우스 소리

클릭과 스크롤은 처음부터 **켜져 있습니다**. 마우스 설정이 없던 버전에서 업데이트해도 새 기본값이 적용됩니다. 직접 꺼 둔 항목과 저장한 음량, 음색, 백그라운드 재생 설정은 유지합니다.

첫 화면에서 **키보드**와 **마우스** 탭을 전환하세요. 상단 **전체 소리** 스위치는 두 탭에 함께 적용됩니다. **키보드 → 타건음**을 끄면 클릭과 스크롤 소리만 들을 수 있습니다.

**마우스** 탭에서 선택한 설정은 마우스와 트랙패드에 똑같이 적용됩니다. 클릭 음색 카드를 누르면 클릭음이 세 번 납니다. 키보드와 스크롤 음색 카드는 약 3초 동안 재생됩니다. 다른 카드를 선택하면 바로 새 소리가 나고, 탭을 바꾸거나 패널을 닫으면 미리 듣기가 멈춥니다.

상단 마우스 그림은 클릭과 스크롤에 맞춰 움직입니다. 그림을 누르면 클릭음을 한 번 들을 수 있습니다. 클릭과 스크롤은 각각 켜거나 끌 수 있고 음량(0~100%)과 음높이(±4반음)를 별도로 조절합니다.

| 입력 | 기본 음색 | 선택 가능한 음색 |
| --- | --- | --- |
| 좌우 클릭과 버튼 뗌 | Soft · 50% | Click · Soft · Wheel · Pop |
| 휠과 두 손가락 스크롤 | Soft · 50% | Click · Soft · Wheel · Glide |

[macOS 마우스 탭](Docs/Sounds.png) · [Windows 마우스 탭](Windows/Mouse.png) · [8초 비교 음원 듣기](Docs/Pointer-demo.wav). 클릭 4개와 스크롤 4개를 카드 순서대로 1초씩 재생합니다. 두 플랫폼이 같은 [합성 코드](Core/Pointer.c)를 사용합니다.

- 휠의 짧은 걸림음을 원하면 **Wheel**을 선택하세요. 손가락 속도에 따라 부드럽게 이어지는 마찰음을 원하면 스크롤에서 **Glide**를 선택하세요.
- 1.5.0 테스트 버전에서 장치별로 설정했다면 기존에 켠 항목을 유지합니다. 자동 모드에서 두 장치 모두 켠 항목은 마우스 음량을 사용합니다.
- macOS에서 **백그라운드에서 재생**을 켜면 키보드 권한을 기다리는 동안에도 클릭과 스크롤 소리를 사용할 수 있습니다. **Pado 안에서만 사용**을 선택하면 모든 입력의 백그라운드 재생이 꺼집니다.
- 단순한 커서 이동과 드래그 이동에는 소리가 나지 않습니다. macOS에서는 관성 스크롤을 건너뜁니다. Windows에서는 드라이버가 Raw Input으로 전달하는 버튼과 휠 이벤트만 지원하며 관성 구간에도 소리가 날 수 있습니다.

## macOS에서 사용하기

1. 처음 실행하면 메뉴바에 **입력 연결** 안내가 열립니다. **입력 모니터링 설정 열기**를 눌러 Pado를 켭니다. macOS가 요청하면 **종료 및 다시 열기**를 선택하세요. 패널을 닫아도 Pado가 승인을 확인하고 자동으로 연결합니다.
   - 권한을 허용하지 않고 먼저 소리를 들어보려면 **Pado 안에서만 사용**을 선택하세요. 나중에 **설정 → 백그라운드에서 재생**을 켜면 다시 안내를 볼 수 있습니다.
2. 원하는 키캡을 누르면 약 3초간 타건음이 재생됩니다. 패널을 열어 둔 채 직접 타이핑해도 됩니다. 음량, 음높이(반음 단위), 키를 뗄 때의 상대 음량과 스테레오 폭을 조절할 수 있습니다.
3. Shift, Control, Option, Command, Caps Lock과 macOS가 전달하는 Fn 키에도 소리가 납니다. 메뉴바 아이콘을 우클릭하면 즉시 전체 소리를 켜거나 끕니다. 패널 아래쪽 왼쪽에는 재생 상태와 현재 Mac 출력 장치가 표시됩니다. 긴 장치 이름은 마우스를 올려 전체 이름을 확인하세요. 오른쪽에는 **설정**과 **종료** 버튼이 있습니다.

### macOS에서 블루투스 출력으로만 듣기

패널 하단의 **설정 → 블루투스 출력에서만 재생**을 켜세요. 기본값은 꺼짐입니다. [설정 화면 보기](Docs/Settings.png)

AirPods을 벗는 등 Mac의 기본 출력이 내장 스피커, 모니터, 유선 헤드폰 등으로 바뀌면 타건음, 클릭음, 스크롤음과 미리 듣기가 멈추고 **블루투스 출력 대기 중**으로 표시됩니다. 블루투스 기기가 다시 기본 출력이 되면 다음 키부터 소리가 납니다. 직접 꺼 둔 타건음은 그대로 꺼져 있습니다.

### macOS에서 입력 모니터링 권한 복구

<details>
<summary>처음 설치했을 때와 권한 복구가 필요할 때의 화면</summary>

<img src="Docs/InputSetup.png" width="310" alt="Pado의 입력 연결 안내와 Pado 안에서만 사용 버튼"> <img src="Docs/InputRecovery.png" width="310" alt="이전에 권한을 요청한 경우에 표시되는 권한 복구 버튼">

</details>

업데이트로 로컬 서명이 바뀌면 macOS에서 Pado의 권한을 다시 허용해야 할 수 있습니다. **설정 → 백그라운드에서 재생**이 켜져 있는지 확인한 다음, 패널 하단의 상태에 따라 진행하세요. 복구 후에는 macOS에서 직접 다시 승인해야 합니다. 목록에 Pado가 보이지 않으면 앱을 다시 열어 **입력 모니터링 설정 열기**를 선택하세요.

| 패널에 표시된 상태 | 해결 방법 |
| --- | --- |
| 입력 모니터링 설정 | 하단 상태를 누르고 **입력 모니터링 설정 열기**를 선택하세요. **시스템 설정 → 개인정보 보호 및 보안 → 입력 모니터링**에서 Pado를 켜세요. 이미 켰는데도 연결되지 않으면 다시 안내 화면에서 **권한 복구 → 초기화 후 다시 요청**을 누르고 Pado를 다시 허용하세요. 이 작업은 Pado의 입력 모니터링 권한만 초기화합니다. |
| 포인터만 재생 · 키보드 설정 | 클릭과 스크롤은 연결되어 있습니다. 다른 앱에서 타건음도 들으려면 하단 상태를 눌러 키보드 입력 모니터링을 설정하세요. |
| 입력 연결 확인 | 권한은 이미 허용되었습니다. **다시 연결하기**를 누르거나 Pado를 종료한 뒤 다시 여세요. |
| 블루투스 출력 대기 중 | Mac의 출력을 블루투스 기기로 바꾸거나 **블루투스 출력에서만 재생**을 끄세요. |

이전 버전에서 복구 버튼이 보이지 않으면 위의 설치 명령으로 1.6.0으로 업데이트하세요.

## 음량 조절

12가지 음색 모두 음량을 0~400%로 조절합니다. 슬라이더 가운데 눈금은 기존 100%이고, 오른쪽 끝은 400%입니다. 시스템 음량은 그대로 유지됩니다.

100%를 넘기면 타건음을 증폭합니다. 여러 키를 동시에 누르거나 소리가 큰 음색을 선택했을 때는 출력 한도에 가까운 부분을 부드럽게 줄입니다.

## 타건음이 늦게 들린다면

블루투스 출력은 기기와 코덱에 따라 지연이 생깁니다. Pado는 시스템의 기본 출력 장치를 사용합니다. 지연이 크면 macOS의 **블루투스 출력에서만 재생** 옵션을 끄고 시스템 설정에서 유선 출력을 선택해 보세요. Windows에서는 장치가 지원하면 짧은 WASAPI 공유 모드 주기를 요청하고, 지원하지 않으면 표준 경로를 사용합니다.

`python3 Tools/onset.py`는 1,200개 누름 음원이 각 최대 진폭의 40%에 처음 도달하기까지 걸린 시간을 측정합니다. 키보드 하드웨어, 운영체제, 출력 장치 지연은 이 값에 포함되지 않습니다.

## 소리 비교

첫 줄은 네 가지 리니어 음색입니다. 새로 설치하거나 **소리 설정 초기화**를 선택하면 **Hush**로 시작합니다. 1.6.0에서는 첫 여덟 음색을 그대로 두고 셋째 줄의 Marble, Silk, Cedar, Onyx를 순서대로 Aqua, Step, Powder, UFO로 교체했습니다. 타건음 유형은 Pado에서 들리는 음색을 설명하며 기계식 스위치의 규격이 아닙니다.

| 데모 구간 | 프리셋 | 스위치 | 타건음 | 녹음 원본과 특징 |
| --- | --- | --- | --- | --- |
| 0~2초 | Walnut | 리니어 | Thocky | Cherry MX Black PBT · 낮고 묵직함 |
| 2~4초 | Velvet | 리니어 | Creamy | Cherry MX Red ABS · 부드러운 고음 |
| 4~6초 | Bubble | 리니어 | Poppy | Cherry MX Black ABS · 짧고 통통 튐 |
| 6~8초 | Hush | 리니어 | Silent | Cherry MX Red ABS · 고음과 잔향을 줄인 저소음 가공 |
| 8~10초 | Pebble | 무접점 | Thocky | Topre Purple Hybrid PBT · 둥글고 깊음 |
| 10~12초 | Linen | 택타일 | Poppy | Cherry MX Brown PBT · 가벼운 반발음 |
| 12~14초 | Coral | 택타일 | Clacky | Cherry MX Brown ABS · 또렷하고 경쾌함 |
| 14~16초 | Glacier | 클릭키 | Clicky | Cherry MX Blue ABS · 선명한 클릭 |
| 16~18초 | Aqua | 리니어 | 도각도각 | 아쿠아축 50g · 둥글고 부드러운 타격음 |
| 18~20초 | Step | 저소음 | 톡톡 | HMX 디딤돌축 · 짧고 또렷한 소리 |
| 20~22초 | Powder | 저소음 | 사각사각 | 딥블루 뽀송축 · 가볍고 잔잔한 마찰음 |
| 22~24초 | UFO | 자석축 | 타닥타닥 | 그라바스타 V60 PRO · 빠르고 선명한 타격음 |

비교용 WAV는 같은 타건 패턴을 열두 번 렌더링했습니다. 앱은 반복음에 작은 음높이와 음량 변화를 줍니다. 비교 음원의 음량은 55%입니다. 처음 설치하거나 **소리 설정 초기화**를 선택하면 모든 슬라이더가 가운데에 놓입니다. 키보드 음량은 100%, 키를 뗄 때의 상대 음량과 좌우 폭은 50%, 클릭과 스크롤 음량은 각각 50%입니다. 음높이는 모두 0반음입니다.

## 권한과 데이터

키의 물리적 위치와 누름·뗌 상태를 음원 선택에 사용합니다. 클릭이나 스크롤 소리를 켜면 버튼 상태와 스크롤 변화량을 사용합니다. 포인터 위치는 저장하거나 전송하지 않습니다. 입력 내용을 문자로 변환하거나 기록·전송하지 않습니다. 다른 앱에서 소리가 나지 않도록 하려면 **백그라운드에서 재생**을 끕니다.

- macOS에서는 키보드에 읽기 전용 CGEventTap을, 클릭과 스크롤에 AppKit 이벤트 모니터를 사용합니다. 보안 입력이 활성화되면 재생을 건너뜁니다. 소리와 재생 설정은 UserDefaults에 저장합니다.
- Windows에서는 Raw Input을 사용합니다. 백그라운드 재생 시 비밀번호 입력칸에서도 소리가 날 수 있습니다. 설정은 현재 사용자의 `HKCU\Software\Pado\Keyboard`에 저장합니다. 로그인 시 실행 설정은 현재 macOS에서만 지원합니다.

기본 출력 장치를 사용합니다. 지연은 오디오 장치와 연결 방식에 따라 달라집니다. 비표준 키는 대체 음원이 재생되거나 소리가 나지 않을 수 있습니다. 길게 누를 때 키 반복은 무시합니다.

## macOS에서 소스 빌드

Xcode Command Line Tools와 macOS 14 이상 SDK가 필요합니다. 음원과 아이콘은 저장소에 포함되어 있습니다.

```sh
git clone https://github.com/chpark-ML/pado.git
cd pado
./build.sh
open dist/Pado.app
```

소스 빌드는 **Pado Source**로 표시됩니다. 1.4.0부터 일반 소스 빌드의 설정과 입력 모니터링 권한은 배포본과 분리됩니다. 처음 실행할 때 **Pado Source**를 별도로 허용하세요. 배포본과 소스 빌드를 동시에 실행하면 타건음이 겹칠 수 있습니다.

| 빌드 | 앱 이름 | 번들 ID |
| --- | --- | --- |
| GitHub 릴리스 · `Tools/release-mac.sh` | Pado | `local.pado.keys` |
| `./build.sh` | Pado Source | `local.pado.keys.source` |
| `./build.sh --dev` | PadoDev | `local.pado.keys.dev` |

각 앱의 권한 복구는 해당 번들 ID의 입력 모니터링에만 적용됩니다. 같은 종류의 앱을 여러 경로에 복사하면 번들 ID가 같으므로 권한이 분리되지 않습니다.

### macOS 개발 및 테스트

다음 명령으로 테스트를 실행합니다.

```sh
./test.sh
```

- 빌드한 맥의 아키텍처에 맞춰 로컬 서명합니다. 공증된 배포판이 아닙니다. 다시 빌드한 뒤 입력 모니터링이 동작하지 않으면 [입력 모니터링 권한을 복구](#macos에서-입력-모니터링-권한-복구)하세요.
- 권한 테스트는 가상의 승인·거절·초기화 응답으로 요청 순서와 자동 재연결을 검사하며 실제 권한을 변경하지 않습니다. 그 외에 C 믹서와 프리셋 표, 2,400개 음원, 좌우 배치, 과부하 처리, 일시 정지, Windows 키 매핑과 클릭 영역, 실제 AVAudioEngine 오프라인 렌더링과 시작을 검사합니다. 새로 렌더링한 비교용 WAV가 `Pado-demo.wav`와 다르면 실패합니다. 소리를 의도적으로 바꿨다면 `./test.sh --update-demo`로 갱신합니다.
- 클릭과 스크롤 테스트는 공통 음색, 입력별 음량과 음높이, 좌우 배치, 연속 스크롤 재생 간격을 확인합니다. 비교 음원은 테스트 중 `.build/Pointer-demo.wav`로 생성됩니다.
- 프리셋의 이름, 튜닝, 색, 표시 순서, 기본값과 데모 패턴은 두 앱과 테스트가 함께 읽는 `Core/Presets.c`에 있습니다. 프리셋을 추가하려면 표 끝에 행을 넣고 같은 파일의 `display_order`에 그 번호를 넣은 뒤, `Resources/<이름>.bank`를 추가하고 `Core/Mixer.h`의 `PADO_BANK_COUNT`를 올립니다. 저장된 설정이 행 번호를 쓰므로 기존 행의 순서는 바꾸지 않습니다.
- `python3 Tools/prepare.py`는 Mechvibes 원본을 내려받아 첫 여덟 음색을 생성합니다. NumPy와 FFmpeg가 필요합니다. 셋째 줄은 저장소의 `.bank` 파일을 그대로 사용합니다. `Tools/icon.sh`는 SwiftUI 디자인에서 아이콘과 개발용 미리보기를 생성합니다.
- `Tools/compiler.sh`는 `build.sh`와 유니버설 `dist/Pado-macOS.zip`을 만드는 `Tools/release-mac.sh`가 함께 쓰는 컴파일과 번들 단계를 정의합니다. 일부 Command Line Tools의 SwiftBridging 선언 중복을 감지하면 현재 빌드에만 가상 파일 오버레이를 적용합니다.
- 코드 형식은 `xcrun clang-format -i <파일>`과 `xcrun swift-format format -i --configuration .swift-format <파일>`로 맞춥니다.

## 음원 출처

Keyboard sounds from Mechvibes (https://mechvibes.com)

첫 여덟 음색은 Mechvibes의 [기본 키보드 음원](https://github.com/hainguyents13/mechvibes/tree/f36dceaf3143cbcbf26835f76aaa18e665667397/soundpacks/keyboard)을 가공했습니다. [원본 음원 라이선스](https://github.com/hainguyents13/mechvibes/blob/f36dceaf3143cbcbf26835f76aaa18e665667397/soundpacks/LICENSE)는 CC BY 4.0입니다.

© Hai Nguyen, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). 원본 녹음을 분할하고 필터, 페이드, 레벨 보정과 리샘플링을 적용했습니다. [원본과 변경 내역](Resources/Credits.txt) · [라이선스](Resources/Mechvibes-LICENSE.txt)

셋째 줄의 Aqua, Step, Powder, UFO에는 위 Mechvibes 라이선스가 적용되지 않습니다. 각 녹음에서 타격음을 분리하고 음량과 시작·끝 부분을 다듬었습니다. 키를 뗄 때는 같은 녹음에서 고른 약한 타격음을 사용합니다.
