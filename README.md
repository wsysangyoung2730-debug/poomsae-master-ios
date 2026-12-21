# 품새 마스터 · Poomsae Master

태권도 품새 심판을 위한 iPhone 앱입니다. 한 기기에서 청·홍 선수의 공인품새 한 번을 연습 채점합니다.

## 연습 채점

1. 상단의 청 선수 또는 홍 선수를 선택합니다.
2. 정확도에서 0.1점 또는 0.3점씩 감점합니다. 실수가 없으면 ‘감점 없음 확인’을 켭니다.
3. 속도와 힘, 조화, 기의 표현에 각각 1.0~2.0점을 입력합니다.
4. 두 선수의 입력을 마치면 ‘연습 결과 보기’에서 정확도, 표현력, 합계를 확인합니다. 결과를 닫으면 다시 수정할 수 있습니다.

점수는 현재 실행 중에만 유지됩니다. 실제 대회 연결, 본부 전송, 공식 승패 판정은 지원하지 않습니다.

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

## 테스트

Xcode의 Product → Test에서 `PoomsaeMasterTests`를 실행합니다. 감점 없는 만점과 미입력 구분, 점수 범위, 감점 취소, 정확도 하한, 청·홍 선수별 입력을 검증합니다.

## 개발 흐름

- `main`은 출시용입니다.
- `develop`은 기능을 통합하고 확인하는 기본 개발 브랜치입니다.
- 작업 전에 이슈를 열고 [Git 작업 규칙](CONTRIBUTING.md)에 따라 최신 `develop`에서 브랜치를 만듭니다.

## 테스트 자료

예제와 테스트에는 가상의 선수와 경기만 사용합니다. 선수 명단, 사진, 실제 경기 접속 정보, 개인 서명 파일은 커밋하지 않습니다.
