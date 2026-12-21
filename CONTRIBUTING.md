# Git 작업 규칙

## 브랜치와 PR

`main`은 출시용입니다. 완료한 작업은 `develop`에 모아 최종 확인합니다.

1. 한 가지 작업을 설명하는 이슈를 열고 GitHub가 부여한 번호를 확인합니다.
2. 최신 `develop`에서 `태그/#이슈번호-작업하는파일` 형식으로 브랜치를 만듭니다.
3. 작업 브랜치에서 변경 목적별로 나누어 커밋합니다.
4. PR 직전에 최신 `develop`을 작업 브랜치에 병합합니다. 충돌을 해결하고 변경 사항을 다시 확인합니다.
5. `develop`을 대상으로 PR을 열어 관련 이슈, 변경 사항과 확인 결과를 적습니다. 확인한 작업을 `develop`에 병합하고 이슈를 정리합니다.

예를 들어 12번 이슈의 README 작업은 다음 순서로 진행합니다.

```sh
git switch develop
git pull --ff-only origin develop
git switch -c 'docs/#12-readme'

git add README.md
git commit -m '[docs] 프로젝트 소개 문서 수정'
git fetch origin develop
git merge origin/develop
git push -u origin 'docs/#12-readme'
```

## 커밋

제목은 `[태그] 작업 내용` 형식으로 공백을 포함해 50자 이내로 작성합니다. 태그는 소문자로 쓰고 작업은 한글 명령조로 간결하게 표현합니다. 추가 설명은 한 줄을 비운 뒤 본문에 적습니다.

| 태그 | 사용 기준 |
| --- | --- |
| `init` | 저장소의 첫 커밋 |
| `feat` | 새로운 기능 구현 |
| `fix` | 버그나 오류 해결 |
| `docs` | README, 템플릿 등 문서 수정 |
| `setting` | 프로젝트 설정 변경 |
| `add` | 사진 등 에셋이나 라이브러리 추가 |
| `refactor` | 기존 코드 리팩터링 또는 수정 |
| `chore` | 중요도가 낮은 기타 수정 |

```text
[feat] 프로젝트 소개 화면 구현
[docs] 팀 소개 문서 수정
[setting] 프로젝트 기본 설정 추가
```
