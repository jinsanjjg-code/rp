# AI 작업 지침 (rp)

Godot 4.4.1 윈도우용 3D RPG. 작업 전에 이 문서를 읽는다.

## 캐시 원칙 (필수)
**모든 설치와 빌드는 캐시를 적극 활용한다.** 새 도구, 의존성, 빌드 단계를 추가할 때는 캐시를 같은 변경에 함께 넣는다.

1. 내려받는 것(엔진, 템플릿, 소스, 에셋, 패키지)은 `actions/cache@v4`로 저장하고, 캐시가 있으면 내려받지 않는다.
2. 컴파일 결과와 증분 빌드 정보(오브젝트, 라이브러리, `.sconsign.dblite`)를 함께 저장한다.
3. 캐시 키에는 버전/커밋 SHA와 입력 파일의 `hashFiles()`를 넣고, `restore-keys`로 부분 복원한다.
4. 버전은 고정한다. `latest`나 브랜치 이름은 쓰지 않는다.
5. 캐시 내용을 바꾸면 키 이름의 버전(`-v1`)을 올린다.

## 현재 캐시 상태
| 대상 | 캐시 |
|---|---|
| Godot, 윈도우 내보내기 템플릿 | 적용 |
| godot-cpp, `bin/`, `.sconsign.dblite` | 적용 |
| apt 패키지 (scons, mingw-w64) | 미적용 |
| Nuked OPL3 소스 | 미적용 |
| Godot 임포트 결과 (`.godot/imported`) | 미적용 |

## 빌드
- GitHub 호스트 러너(`ubuntu-latest`)에서 `.github/workflows/build.yml`이 빌드한다. `main`에 푸시하면 실행된다.
- 결과는 [Releases](https://github.com/jinsanjjg-code/rp/releases), 로그는 `ci-log` 브랜치의 `status.txt`와 `build.log`.
- `status.txt`의 커밋 SHA가 방금 올린 커밋인지 확인한 뒤에 성공/실패를 보고한다. 워크플로 문법 오류는 `ci-log`에 남지 않는다.
- 현재 AI 연결은 `.github/workflows/`를 쓸 수 없다(403). 워크플로 변경은 내용을 제안하고 사용자가 붙여넣는다.
- `ci/build.yml`은 예전 사본이다. 기준은 `.github/workflows/build.yml`.
- YAML 값에 `: `(콜론+공백)이 있으면 블록 문자열(`|`)이나 따옴표를 쓴다.

## 코드 구조
`main.tscn` → `bigworld.gd`(대형 월드, 지하, 물리) → `game.gd`(오디오) → `world.gd`(날씨, 하천) → `main.gd`(마을, 플레이어). 메시는 `poly.gd`, 소리는 `audio.gd`와 `native/`(OPL3).

모든 지형과 구성요소는 폴리곤으로 만든다(유체와 파티클 제외).
