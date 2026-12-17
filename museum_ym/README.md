# MUSEUM_ym · 연수 실습용 v1.0

AI와 함께 다시 만나는 미술관

## 들어 있는 기능

- 시카고 미술관의 고흐 《아를의 침실》, 모네 《수련》 감상 (공개 영역 CC0 확인 후 빌드 때 이미지 다운로드, 앱에 포함)
- 관찰 → 근거 → 해석의 고정 질문형 감상 가이드, 감상 기록 저장/열람/삭제
- 기기 카메라로 직접 작품 촬영 및 감상 기록 작성
- 로컬 알림 테스트 (설정에서 즉시 발송, 예약/서버 푸시 알림은 아님)
- 화면 모드: 기기 설정, 라이트, 다크
- iPhone/iPad 및 Android 화면 대응
- 파란 바탕의 독자적인 M 위치 핀 앱 아이콘

실제 생성형 AI 모델과의 대화, 학생 정보 수집, 온라인 미술관 검색, 서버 및 구글 시트 동기화는 이번 버전에 포함하지 않았습니다.
텍스트와 설정은 SharedPreferences, 촬영 사진 파일은 앱 내부 문서 폴더에 저장합니다.
앱 삭제 시 기록이 사라질 수 있으므로 연구용 자료 저장에 사용하기 전 백업 및 연구윤리 절차를 마련해 주세요.

## GitHub에 올리기 (Flutter 설치 불필요)

1. GitHub에 로그인합니다.
2. 오른쪽 위 + → New repository를 누릅니다.
3. Repository name에 `museum_ym`을 입력하고 Private으로 생성합니다.
4. 제공받은 ZIP을 압축 해제합니다.
5. GitHub 저장소의 uploading an existing file 또는 Add file → Upload files에서 압축 해제된 `museum_ym` 폴더 **안의 내용물**을 올립니다. 폴더 구조가 유지되어야 합니다.
6. 반드시 저장소의 루트에 `app/`, `scripts/`, `README.md`, `.github/workflows/build.yml`이 있는지 확인하고 Commit changes를 누릅니다.
   - 웹 업로드에서 숨김 폴더 `.github`가 누락되면 Add file → Create new file을 누르고 파일명을 `.github/workflows/build.yml`로 입력한 뒤 ZIP의 동명 파일 내용을 복사하여 저장합니다.
7. Actions 메뉴 → MUSEUM_ym Android & iOS → 실행 내역을 확인합니다. push 때 자동 실행됩니다.
8. 직접 다시 빌드하려면 해당 워크플로의 Run workflow를 누릅니다.
9. 두 job이 성공하면 실행 상세 화면 아래 Artifacts에서 MUSEUM_ym-android와 MUSEUM_ym-ios를 다운로드하고 압축을 풉니다.

### GitHub에 올라가야 할 구조

```
museum_ym (저장소 루트)
├── .github/workflows/build.yml
├── app/
│   ├── lib/main.dart
│   ├── test/widget_test.dart
│   ├── analysis_options.yaml
│   └── pubspec.yaml
├── scripts/prepare.py
├── .gitignore
└── README.md
```

Android/iOS 네이티브 프로젝트 파일은 GitHub Actions에서 최신 stable Flutter 템플릿을 통해 생성합니다.
개인 PC에 Flutter SDK나 Xcode, Android Studio를 설치하지 않아도 됩니다.
Actions 사용량/빌드 시간 제한은 GitHub 계정 및 요금제에 따라 다릅니다.

## 설치 및 테스트

- Android: `MUSEUM_ym.apk`는 실습용 APK입니다. Android 기기로 옮겨 설치합니다. 출처 미확인 앱 설치 권한이 필요할 수 있습니다. 배포용 키를 설정하지 않았으므로 스토어용 빌드는 아닙니다.
- iOS: `MUSEUM_ym-unsigned.ipa`는 서명하지 않은 패키지입니다. 그 자체로 iPhone/iPad에 설치할 수 없습니다. 연수에서 안내한 서명 도구와 Apple 계정 또는 적절한 개발자 서명으로 설치해야 합니다. 서명 도구/계정 상태에 따라 설치 여부가 달라집니다.
- 앱 실행 → 작품 감상 → 기록 저장 → 감상 기록 메뉴 확인 → 카메라 촬영 → 설정에서 알림 보내기 순으로 테스트합니다.

## 개발 설정

- Flutter stable, Dart null safety, ChangeNotifier + SharedPreferences
- 프로젝트 이름: museum_ym; 조직: com.mym
- 표시 이름 (Android/iOS): MUSEUM_ym
- Android ID: com.mym.museum_ym; iOS Bundle ID: com.mym.museumYm (iOS 번들 ID에는 밑줄을 사용하지 않음)
- 사용 패키지: image_picker, path_provider, flutter_local_notifications, shared_preferences
- iOS Info.plist에 카메라 및 사진 설명 자동 추가. 알림은 시스템 권한 요청을 실행.
- Android는 외부 카메라 앱의 촬영 인텐트를 사용하므로 별도 CAMERA 권한을 요청하지 않음. 알림 POST_NOTIFICATIONS 권한만 선언 및 요청.
- Android core library desugaring 설정 및 알림 아이콘 리소스 keep 설정 자동 반영.
- 현재 home_widget/WorkManager 사용하지 않음. 향후 사용하는 경우 패키지 버전에 맞춰 ProGuard 설정 확인 필요.
- CI에서 flutter analyze와 flutter test 수행 후 빌드.

## 확인 범위 및 제한

이 ZIP에는 소스 및 빌드 설정이 들어 있습니다. 아직 GitHub Actions를 실행하거나 실기기 설치 검증을 완료한 상태가 아닙니다. 첫 실행에서 최신 Flutter 템플릿, 패키지 호환성, 미술관 API 접근 등을 확인해야 합니다. 만약 오류가 발생하면 Actions의 실패한 job/step 로그를 공유해 주세요.

## 참고

- Flutter: https://docs.flutter.dev/
- 시카고 미술관: https://api.artic.edu/docs/
- image_picker: https://pub.dev/packages/image_picker/versions/1.1.2
- flutter_local_notifications: https://pub.dev/packages/flutter_local_notifications/versions/19.5.0
