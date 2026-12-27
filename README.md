<div align="center">

<img src="docs/icon.png" width="112" alt="">

# D3 NoMoreHelper

### [⬇ 다운로드](https://github.com/koreazombie/d3noMoreHelper/releases/latest/download/D3NoMoreHelper.zip)

**Apple Silicon Mac을 위한 디아블로 III 키 반복 도우미**

[English](README.en.md)

<img src="docs/screenshot-ko.jpg" width="640" alt="D3 NoMoreHelper 화면: 기술 키캡 6개, 누르는 동안 반복, 일시정지키, 채팅·귀환 중 멈춤, 클릭 보호">

</div>

> [!WARNING]
> 키 입력을 자동화하는 프로그램은 블리자드의 이용 약관에 어긋날 수 있고, **계정이 제재될 수 있습니다.** 사용 여부와 결과는 사용자의 책임입니다. 이 앱에는 탐지를 피하는 기능이 없으며 앞으로도 넣지 않습니다.

## 소개

정해 둔 기술 키와 마우스 클릭을 일정한 간격으로 반복해 주는 Mac 앱입니다. Windows용 [D3Helper 2.0](https://d3helper.co.kr)의 기능을 목표로 삼고, 화면과 코드는 Mac에 맞춰 Swift와 SwiftUI로 새로 만들었습니다.

아직 초기 버전입니다. 실제 게임에서의 동작은 충분히 검증되지 않았으니, 문제가 있으면 이슈로 알려 주세요.

## 기능

| 기능 | 설명 |
|---|---|
| **시작/정지 키** | 키 하나로 시작하고, 다시 누르면 멈춥니다. |
| **기술 6개 × 세팅 4개** | 기술마다 키와 간격(ms)을 정하고, 직업별 세팅을 한 번에 바꿉니다. 마우스 버튼도 등록할 수 있습니다. |
| **누르는 동안 반복** | 지정한 키를 누르고 있는 동안 좌클릭, 우클릭 또는 원하는 키 3개를 반복합니다. 정지 상태에서도 동작합니다. |
| **일시정지키** | 누르고 있는 동안, 일시정지를 켜 둔 기술만 멈춥니다. 최대 3개입니다. |
| **채팅 중 멈춤** | `Enter`로 채팅을 열면 모든 반복이 멈추고, `Enter`나 `Esc`로 닫으면 이어집니다. 끌 수 있습니다. |
| **귀환하면 멈춤** | 반복 중에 귀환 키(기본 `T`)를 누르면 시작 키를 다시 누를 때까지 모든 반복이 멈춥니다. 귀환이 끊기지 않고 마을에서도 멈춰 있습니다. 정해 둔 시간 뒤에 저절로 이어지게 바꿀 수도 있습니다. 키 입력만 보므로 지도의 순간이동으로 마을에 가면 멈추지 않습니다. |
| **클릭 보호** | 스킬바, 미니맵 같은 게임 UI 위에서는 자동 클릭을 막습니다. 게임 창 크기에 자동으로 맞춥니다. |
| **설정 파일** | 설정은 자동 저장되며, `.d3nmh` 파일로 내보내고 불러올 수 있습니다. |

이런 점도 신경 썼습니다.

- **게임이 맨 앞에 있을 때만 동작합니다.** 다른 앱으로 전환하면 바로 멈추고, 돌아오면 이어집니다.
- **게임 창 밖은 클릭하지 않습니다.**
- **한/영 상태와 상관없습니다.** 글자가 아니라 키의 위치로 인식합니다.
- **겹치는 키를 알려 줍니다.** 한 키를 두 가지 기능에 쓰면 화면에 표시됩니다.
- **네트워크를 쓰지 않습니다.** 누른 키를 기록하거나 전송하지 않습니다.

## 요구 사항

- Apple Silicon Mac (Intel Mac은 지원하지 않습니다)
- macOS 14 이상
- Mac용 디아블로 III

디아블로 IV와 디아블로 II: 레저렉션은 Mac 버전이 없어 지원하지 않습니다.

## 설치

1. [D3NoMoreHelper.zip](https://github.com/koreazombie/d3noMoreHelper/releases/latest/download/D3NoMoreHelper.zip)을 내려받아 압축을 풉니다.
2. `D3NoMoreHelper.app`을 응용 프로그램 폴더로 옮기고 엽니다.
3. macOS가 막으면 창을 닫고 **시스템 설정 → 개인정보 보호 및 보안**으로 갑니다. 아래쪽에서 D3NoMoreHelper 옆의 **그래도 열기**를 누릅니다. 처음 한 번만 하면 됩니다.

macOS가 막는 이유는 이 앱이 Apple의 유료 개발자 인증(공증)을 받지 않았기 때문입니다. 꺼려지면 아래 방법으로 직접 빌드하세요. 버전별 파일과 변경 내용은 [릴리스](https://github.com/koreazombie/d3noMoreHelper/releases/latest)에 있습니다.

### 직접 빌드하기

Xcode 없이 명령줄 도구(Swift 6 이상)만 있으면 됩니다.

```bash
xcode-select --install
```

```bash
git clone https://github.com/koreazombie/d3noMoreHelper.git
```

```bash
cd d3noMoreHelper && scripts/build-app.sh
```

만들어진 `build/D3NoMoreHelper.app`을 응용 프로그램 폴더로 옮겨 실행하세요.

### 손쉬운 사용 권한

키를 감지하고 게임에 보내려면 권한이 필요합니다. 앱에서 **권한 설정 열기**를 누르고 **시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용**에서 D3 NoMoreHelper를 켜세요. 앱을 다시 실행할 필요는 없습니다.

앱을 새 버전으로 바꾸거나 다시 빌드한 뒤 권한이 켜져 있는데도 동작하지 않으면, 옛 권한을 지우고 **권한 설정 열기**부터 다시 하세요. 스위치를 껐다 켜는 것으로는 풀리지 않습니다. 임시 서명을 쓰기 때문에 빌드가 바뀔 때마다 macOS가 다른 앱으로 봅니다.

```bash
tccutil reset Accessibility io.github.koreazombie.d3nomorehelper
```

## 사용법

1. **시작/정지 키**의 키캡을 누르고 원하는 키를 입력합니다. `Esc`를 누르면 지워집니다.
2. 기술 키캡에는 게임 기본 키(`1`~`4`, 좌클릭, 우클릭)가 들어 있습니다. 쓸 기술 아래에 반복 간격을 적습니다. `1000`은 1초이고 `0`은 끔입니다. 게임에서 키를 바꿨다면 키캡을 누르고 새 키를 입력하세요. 좌클릭과 우클릭은 키캡을 우클릭해 고릅니다.
3. 게임으로 돌아가 시작/정지 키를 누릅니다.

간격은 최소 10ms입니다. 너무 짧으면 다른 기술이 나가지 않을 수 있으니 넉넉한 값에서 줄여 가세요. 시작/정지 키는 채팅에서 쓰지 않는 기능 키나 마우스 버튼을 추천합니다.

### Cmd+Tab이 안 될 때

전체 화면에서 `⌘ Tab`으로 나갈 수 없다면 게임이 시스템 단축키를 막고 있는 것일 수 있습니다. 게임에서 `Esc` → **설정 → Mac 사용자**로 가서 **OS 단축키 비활성화** 항목을 끄세요. 번역은 조금 다를 수 있습니다.

## 알려진 한계

- 채팅창이 열렸는지는 `Enter`와 `Esc`로만 짐작합니다. 확인 창에서 `Enter`를 누르거나 마우스로 채팅창을 여닫으면 어긋날 수 있습니다. 반복이 멈춰 있으면 `Enter`를 한 번 더 누르세요. 시작/정지 키가 마우스 버튼이나 기능 키라면 그 키를 눌러도 이어집니다.
- 클릭 보호 영역은 1080p 화면을 기준으로 잡은 근사값이라 실제 UI와 조금 다를 수 있습니다.
- D3Helper의 `.d3helper` 파일은 불러올 수 없습니다.

## 개발

```bash
swift test
```

`plugin for module 'TestingMacros' not found` 오류가 나면 플러그인 위치를 알려 주세요.

```bash
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

- `Sources/HelperCore`: 설정, 반복 규칙, 타이머, 클릭 보호. 화면 없이 테스트할 수 있습니다.
- `Sources/D3NoMoreHelper`: 키 감지와 전송, SwiftUI 화면.

## 감사의 말

[sunghyuk/D3-Skill-Assistant](https://github.com/sunghyuk/D3-Skill-Assistant)를 현대화하려던 데서 출발했습니다. 원본의 코드와 이미지는 포함하지 않습니다. 기능 구성은 [D3Helper](https://d3helper.co.kr)를 참고했습니다.

두 프로젝트와는 제휴 관계가 없습니다. Diablo와 Blizzard Entertainment는 Blizzard Entertainment, Inc.의 상표이며, 이 프로젝트는 블리자드와 관련이 없습니다.

## 라이선스

[Apache License 2.0](LICENSE)
