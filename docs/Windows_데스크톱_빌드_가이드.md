# Windows 데스크톱(.exe) 빌드 가이드

Inspection Master는 Flutter로 개발된 앱으로, **Windows용 실행 파일(.exe)은
반드시 Windows PC에서 직접 빌드**해야 합니다 (Flutter 정책상 Mac/Linux에서
Windows용으로 교차 빌드 불가). 아래 순서대로 진행하면 누구나 쉽게 만들 수
있습니다.

---

## 1. 사전 준비물 설치 (Windows PC 기준)

### 1-1. Flutter SDK 설치
1. https://docs.flutter.dev/get-started/install/windows 접속
2. Flutter SDK zip 다운로드 후 원하는 폴더(예: `C:\src\flutter`)에 압축 해제
   - ⚠️ `C:\Program Files` 처럼 관리자 권한이 필요한 경로는 피해주세요.
3. 환경변수 PATH에 `C:\src\flutter\bin` 추가
   - 시작 메뉴 → "환경 변수 편집" 검색 → 시스템 변수의 `Path`에 추가

### 1-2. Visual Studio 2022 설치 (Windows 데스크톱 빌드 필수)
1. https://visualstudio.microsoft.com/ko/downloads/ 에서
   **Visual Studio 2022 Community(무료)** 다운로드
2. 설치 시 워크로드에서 **"C++를 사용한 데스크톱 개발"**을 반드시 체크
   (이 구성요소가 없으면 Windows 빌드가 실패합니다)

### 1-3. 설치 확인
명령 프롬프트(cmd) 또는 PowerShell을 열고 아래 명령 실행:
```
flutter doctor
```
`[√] Visual Studio - develop Windows apps` 항목에 체크(√)가 떠야 합니다.
만약 X 표시가 있다면 1-2단계를 다시 확인하세요.

---

## 2. 프로젝트 빌드하기

1. 전달받은 `InspectionMaster_source.zip` 압축을 원하는 폴더에 풉니다.
   (예: `C:\projects\flutter_app`)
2. 명령 프롬프트(cmd)를 열고 압축 푼 폴더로 이동합니다.
   ```
   cd C:\projects\flutter_app
   ```
3. 의존성 패키지를 받습니다.
   ```
   flutter pub get
   ```
4. Windows용 릴리즈 빌드를 실행합니다.
   ```
   flutter build windows --release
   ```
5. 빌드가 완료되면(3~10분 소요) 아래 경로에 실행 파일이 생성됩니다.
   ```
   build\windows\x64\runner\Release\
   ```
   이 폴더 안의 `flutter_app.exe`(또는 `inspectionmaster.exe`)를 더블클릭하면
   바로 실행됩니다.

---

## 3. 배포용 폴더 만들기 (유관부서에 전달할 때)

Windows 앱은 설치 파일 하나(.exe/.msi)가 아니라 **폴더 전체**를 함께
배포해야 정상 동작합니다. `.exe` 파일만 복사하면 실행되지 않습니다.

1. `build\windows\x64\runner\Release\` 폴더 전체를 복사합니다.
2. 이 폴더를 zip으로 압축해서 전달합니다. (예: `InspectionMaster_Windows.zip`)
3. 받는 사람은 압축을 풀고, 그 안의 `.exe` 파일을 더블클릭하면 설치 과정
   없이 바로 실행됩니다 (Flutter Windows 앱은 별도 설치 없이 실행 가능한
   포터블 방식입니다).
4. 바탕화면에 바로가기를 만들고 싶다면 `.exe` 파일 우클릭 →
   "바로 가기 만들기" → 바탕화면으로 이동

---

## 4. 참고 / 자주 발생하는 오류

| 오류 메시지 | 해결 방법 |
|---|---|
| `Unable to find suitable Visual Studio toolchain` | Visual Studio 2022 설치 시 "C++를 사용한 데스크톱 개발" 워크로드 미설치 → 1-2 재확인 |
| `flutter: command not found` (또는 인식 안 됨) | 환경변수 PATH에 Flutter bin 경로 추가 안 됨 → 1-1 재확인, cmd 재시작 |
| 빌드는 성공했는데 실행 시 흰 화면/바로 꺼짐 | `Release` 폴더 전체가 아니라 .exe 파일만 복사한 경우 → 폴더 전체를 통째로 복사 |
| `flutter pub get` 실패 (네트워크 오류) | 사내 방화벽/프록시가 pub.dev 접근을 막는 경우 → 외부 인터넷 가능한 네트워크에서 시도 |

---

## 5. 왜 Windows에서만 빌드가 가능한가요?

Flutter 데스크톱 빌드는 각 운영체제의 네이티브 컴파일러(Windows는 MSVC,
Mac은 Xcode, Linux는 GCC/Clang)를 사용하기 때문에, 반드시 **목표
운영체제와 동일한 PC**에서 빌드해야 합니다. 이는 Flutter/Dart 자체의
설계상 제약으로, 별도의 클라우드 서버에서는 Windows용 .exe를 만들 수
없습니다. 따라서 위 가이드대로 Windows PC에서 직접 빌드를 진행해
주셔야 합니다.
