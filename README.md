# 품새 마스터 · Poomsae Master

태권도 품새 심판을 위한 iPhone 앱입니다. 공인품새의 정확도와 표현력 배점을 확인할 수 있습니다.

## 실행

1. `git switch develop`으로 개발 브랜치를 선택합니다.
2. Xcode 16 이상에서 `PoomsaeMaster.xcodeproj`를 엽니다.
3. `PoomsaeMaster` 스킴과 iOS 17 이상 iPhone 시뮬레이터를 선택하고 실행합니다.

실제 기기에는 Signing & Capabilities에서 본인 팀과 사용 가능한 Bundle Identifier를 지정합니다. 저장소의 `com.example.PoomsaeMaster`는 개발용 예시입니다. 앱 설치에 필요한 개인 서명 설정은 커밋에서 제외합니다.

서명 없이 빌드만 확인하려면 다음 명령을 사용합니다.

```sh
xcodebuild -project PoomsaeMaster.xcodeproj -scheme PoomsaeMaster \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## 개발 흐름

- `main`은 출시용입니다.
- `develop`은 기능을 통합하고 확인하는 기본 개발 브랜치입니다.
- 작업 전에 이슈를 열고 [Git 작업 규칙](CONTRIBUTING.md)에 따라 최신 `develop`에서 브랜치를 만듭니다.

## 테스트 자료

예제와 테스트에는 가상의 선수와 경기만 사용합니다. 선수 명단, 사진, 실제 경기 접속 정보, 개인 서명 파일은 커밋하지 않습니다.
