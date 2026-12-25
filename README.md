<div align="center">

# 🧗 CRUX

**당긴 만큼 보이는 클라이밍 손가락 근력 트레이너**

로드셀 측정기(StrengthMeter)를 블루투스로 연결해<br/>
힘을 실시간으로 확인하고, 기록하고, 인터벌로 훈련합니다.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-12%2B-3DDC84?logo=android&logoColor=white)
![BLE](https://img.shields.io/badge/Bluetooth-LE-0082FC?logo=bluetooth&logoColor=white)
![Language](https://img.shields.io/badge/UI-한국어%20%7C%20English-555555)

</div>

---

## ✨ 주요 기능

### 📈 실시간 측정
- 현재 하중, 최대 하중, 반복(rep) 수를 바로 표시
- 힘 그래프와 이전 최고 기록(BEST) 기준선
- 측정 시간 타이머 (초:밀리초)

### ⏱️ 인터벌 훈련
- **Threshold의 90%에 도달하면 자동 시작** (기본값: 그립·손별 이전 BEST)
- RUN / REST / REPS 자유 설정 (기본 7초 / 3초 / 6회)
- 시작 기준 위쪽을 색으로 강조
- 설정한 REPS 전체를 1세트로 저장

### 📒 훈련 기록
- 그립·손(왼손 / 오른손 / 양손)별 최고 기록과 추이 그래프
- 기록을 왼쪽으로 밀어 손 변경·지우기, 기록 삭제
- 기본 그립 7종 제공, 나만의 그립 추가 가능

### ⚙️ 편의 기능
- 한국어 / English
- 화면 항상 켜짐
- 영점 설정, 추를 이용한 보정, 개발자 옵션

## 🚀 시작하기

**준비물**
- Flutter SDK (Dart 3.14.2 이상)
- Android 12 (API 31) 이상 기기, 또는 iOS 15 이상 아이폰 (iOS는 아직 실기기 확인 전)
- BLE 측정기 (장치 이름이 `StrengthMeter`로 시작)

```bash
git clone https://github.com/inabauer/crux_climing.git
cd crux_climing
flutter pub get
flutter run
```

**아이폰에서 실행하기** (Mac과 Xcode 필요)
1. `ios/Runner.xcworkspace`를 Xcode로 엽니다.
2. Runner → Signing & Capabilities에서 본인의 Team을 고르고, Bundle Identifier를 `com.example.crux`에서 고유한 값으로 바꿉니다.
3. 아이폰을 연결하고 `flutter run`을 실행합니다.

**웹에서 실행하기**

```bash
flutter run -d chrome     # 개발
flutter build web         # 배포 파일: build/web
```

- 블루투스는 Web Bluetooth를 지원하는 브라우저에서만 됩니다. (PC·Android의 Chrome/Edge. **아이폰의 Safari·Chrome, Firefox는 안 됩니다.**)
- 아이폰은 [Bluefy](https://apps.apple.com/app/id1492822055) 앱에서 배포 주소를 열어 사용합니다. (실기기 확인 전)
- `main`에 push하면 GitHub Pages로 배포됩니다. (저장소 Settings → Pages → Source: GitHub Actions)
- 배포할 때는 HTTPS 주소여야 합니다. (`localhost`는 예외)
- **장치 검색**을 누르면 브라우저의 선택 창이 뜹니다. 거기서 고른 뒤 목록에서 눌러 연결합니다.
- 기록은 브라우저에 저장되며 앱의 기록과 공유되지 않습니다.

## 🕹️ 사용법

1. **연결**: Measure 탭 하단의 **CRUX DEVICE** → **장치 검색** → 기기 선택
2. **보정**: Calibrate 탭에서 영점 설정 → 무게를 아는 추를 걸고 보정<br/>
   (기기에 저장된 보정 값이 있으면 연결할 때 자동으로 불러옵니다.)
3. **측정**: 그립과 손을 고르고 **START MEASUREMENT**
4. **인터벌**: **인터벌 모드**를 켜고 **START INTERVAL**

## 🔌 펌웨어 연동 규격

| 구분 | UUID | 동작 | 데이터 (ASCII) |
|---|---|---|---|
| Service | `12345678-1234-1234-1234-1234567890ab` | | |
| 측정값 | `12345678-1234-1234-1234-1234567890ac` | Notify | 정수 raw 값 (예: `12345`) |
| 보정값 | `12345678-1234-1234-1234-1234567890ae` | Read | `offset,factor,deadband` |

```
kg = (raw − offset) / factor        |raw − offset| < deadband 이면 0 kg
```

## 🗂️ 프로젝트 구조

```
lib/
├── core/          테마, 언어, 앱 설정
└── features/
    ├── bluetooth/     BLE 검색·연결·데이터 수신
    ├── calibration/   영점·무게 보정
    ├── measurement/   실시간 측정 화면
    └── training/      인터벌, 그립, 기록
```

## 🧪 테스트

```bash
flutter analyze
flutter test
```

## 🚧 알려진 제한

- 일반 측정 중에 BLE 연결이 끊기면 그 측정은 저장되지 않습니다. (인터벌 모드는 저장합니다.)
- 기록은 폰에만 저장되며, 앱을 삭제하면 함께 사라집니다.
