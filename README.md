# Pado

맥 메뉴바에서 키보드 타건음을 재생하는 한국어 앱입니다. macOS 14 이상에서 실행할 수 있습니다.

[네 가지 타건음 비교하기 · WAV, 8초](https://github.com/chpark-ML/Pado/raw/refs/heads/main/Pado-demo.wav)

<img src="Pado.png" alt="Pado에서 키보드 소리와 음량, 음높이, 키를 뗄 때의 음량, 좌우 폭을 조절하는 화면" width="368">

## 빌드하고 실행하기

Xcode Command Line Tools와 macOS 14 이상 SDK가 필요합니다. 음원과 아이콘은 저장소에 포함되어 있습니다.

```sh
git clone https://github.com/chpark-ML/Pado.git
cd Pado
./build.sh
open dist/Pado.app
```

## 사용하기

1. 처음 실행하면 메뉴바 키보드 아이콘 아래에 패널이 열립니다.
2. 원하는 키캡을 선택하고 재생 버튼을 누릅니다. 패널을 열어 둔 채 직접 타이핑해도 됩니다. 음량, 음높이(반음 단위), 키를 뗄 때의 상대 음량과 스테레오 폭을 조절할 수 있습니다.
3. 다른 앱에서 사용하려면 하단 **다른 앱에서도 듣기**를 누르고 설정에서 같은 이름의 스위치를 켭니다. macOS의 **시스템 설정 → 개인정보 보호 및 보안 → 입력 모니터링**에서 Pado를 허용합니다. macOS가 요청하면 앱을 종료한 뒤 다시 실행합니다.
4. 특정 앱이 맨 앞에 있을 때 소리를 끄려면 그 앱을 실행한 뒤 Pado 설정의 **자동 음소거 앱**에서 선택합니다. 메뉴바 아이콘을 우클릭하면 즉시 타건음을 켜거나 끕니다. 패널 오른쪽 아래 전원 버튼은 앱을 종료합니다.

| 데모 구간 | 프리셋 | 녹음 원본 |
| --- | --- | --- |
| 0~2초 | Pebble | Topre Purple Hybrid PBT |
| 2~4초 | Walnut | Cherry MX Black PBT |
| 4~6초 | Linen | Cherry MX Brown PBT |
| 6~8초 | Glacier | Cherry MX Blue ABS |

비교용 WAV는 같은 타건 패턴을 네 번 렌더링했습니다. 앱은 반복음에 작은 음높이와 음량 변화를 줍니다. 데모의 음량은 55%, 앱 기본 음량은 40%입니다.

## 권한과 데이터

처음에는 앱 내부에서만 동작합니다. 전역 모드에서는 읽기 전용 CGEventTap을 사용합니다. 키의 물리적 위치와 누름·뗌 상태를 음원 선택에만 사용합니다. 키 입력을 문자로 변환하거나 로그에 남기지 않습니다. 사용자 설정과 직접 고른 음소거 앱의 식별자 및 이름을 UserDefaults에 저장합니다. 네트워크 통신이 없으며 macOS 보안 입력이 활성화된 동안은 키 이벤트를 건너뜁니다.

기본 출력 장치를 사용합니다. 지연은 오디오 장치와 연결 방식에 따라 달라집니다. 비표준 키는 대체 음원을 사용하며 키 반복은 무시합니다.

## 개발

다음 명령으로 테스트를 실행합니다.

```sh
./test.sh
```

- 빌드한 맥의 아키텍처에 맞춰 로컬 서명합니다. 공증된 배포판이 아닙니다. 다시 빌드한 뒤 입력 모니터링이 동작하지 않으면 기존 항목을 제거하고 새 앱을 추가합니다.
- 테스트는 C 믹서, 800개 음원, 좌우 배치, 과부하 처리, 일시 정지, 실제 AVAudioEngine 오프라인 렌더링과 시작을 검사합니다. 비교용 WAV도 갱신합니다. Python 3가 필요합니다.
- `python3 Tools/prepare.py`는 원본을 다시 내려받아 PCM 음원 뱅크를 생성합니다. NumPy와 FFmpeg가 필요합니다. `Tools/icon.sh`는 SwiftUI 디자인에서 아이콘과 개발용 미리보기를 생성합니다.
- `Tools/compiler.sh`는 일부 Command Line Tools의 SwiftBridging 선언 중복을 감지하면 현재 빌드에만 가상 파일 오버레이를 적용합니다.

## 음원 출처

Keyboard sounds from Mechvibes (https://mechvibes.com)

© Hai Nguyen, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). 원본 녹음을 분할하고 필터, 페이드, 레벨 보정과 리샘플링을 적용했습니다. [원본과 변경 내역](Resources/Credits.txt) · [라이선스](Resources/Mechvibes-LICENSE.txt)
