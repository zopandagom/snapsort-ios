# 개발 규칙: 해야 할 것 / 하지 말아야 할 것

사람과 Claude 모두에게 적용된다. 표의 "강제" 열은 어디서 자동으로 막히는지다. 빈칸이면 리뷰에서 잡는다.

## 1. 아키텍처
| ✅ 해야 할 것 | ❌ 하지 말아야 할 것 | 강제 |
|---|---|---|
| Model 상태는 `public private(set) var` | View 나 다른 타입이 Model 상태를 직접 대입 | 컴파일러 |
| View 는 이벤트 메서드(`onAppear()`, `xxxTapped()`, `xxxChanged(_:)`)만 호출 | `$model.x` 양방향 바인딩 | `no_two_way_model_binding` |
| 외부 시스템은 Client 로 감싸고 Interface / Impl / Testing 으로 나눈다 | Feature·App·Extension 에서 `import Photos`, `import Vision`, `import SwiftData`, `import BackgroundTasks` 등 | `system_framework_only_in_impl` |
| Impl 은 조립 지점(App·위젯 Extension)에서만 만들어 주입 | Feature·Interface·Testing 이나 다른 Client 의 Impl 에서 `import …Impl` (Impl 이 다른 Client 를 조합할 때는 그 Interface 만) | `impl_import_only_in_assembly` |
| 위젯 갱신 요청은 WidgetTimeline Client 로 (보관함은 값이 바뀔 때만 요청하는 중복 제거와 테스트를 거친다. App init 의 실행마다 1회 요청과 저장소에 쓴(여행 교체 제외) BG 실행(처리·계속 처리 작업) 뒤 1회 요청은 예외, ARCHITECTURE §4 만료 임박 위젯) | Client Impl 밖(App·Extension·Feature·Shared·Interface·Testing)에서 `WidgetCenter` 를 직접 부르기 | `widget_center_only_in_impl` |
| 앱 실행 시간 빌리기와 BG 처리 작업·사용자가 시작한 계속 처리 작업(`BGContinuedProcessingTask`)은 BackgroundIndexing Client 로 (앱이 뒤로 갈 때 진행 중 저장이 끝난 뒤 돌려주는 순서와 두 작업이 겹칠 때를 한곳에서 맞추고 대역으로 테스트한다. 두 핸들러 등록은 App init 에서 한 번, 계속 처리 제출은 Feature 의 사용자 시작 이벤트(첫 분류 자동·진행 카드 버튼)에서만, ARCHITECTURE §4 인덱싱) | Client Impl 밖에서 `beginBackgroundTask`·`performExpiringActivity` 를 부르거나 `BackgroundTasks` 를 import | `background_task_only_in_impl`, `system_framework_only_in_impl` |
| Fake 는 Testing 모듈에 두고 Tests·Example 에서만 사용 | 프로덕션 코드(App·Extension·Feature Sources·Interface·Impl)에서 `import …Testing` | `testing_import_not_in_production` |
| `#Preview` 는 Feature 의 Example 타깃에 | Feature Sources 에 Fake 를 만들어 Preview 작성 | |
| Feature 끼리 필요한 공유는 Client 나 Shared(Core) 로 | Feature 가 다른 Feature 에 의존 | 템플릿 |
| Shared 는 Client 와 Apple 데이터 프레임워크 없이 | Shared 에서 Client 모듈이나 Apple 데이터 프레임워크 import | `shared_independent_of_clients`, `system_framework_only_in_impl` |
| 좌표는 Core `Coordinate` 로 넘긴다 | Shared·Interface·Testing 에서 `import CoreLocation`, `import MapKit` | `location_map_only_outside_shared_interface` |
| 화면 코드는 Feature·DesignSystem 에 둔다 | Core 에서 `import SwiftUI`, `import UIKit` | `core_no_ui_framework` |
| 색·버튼·카테고리 아이콘·글꼴은 DesignSystem 기준값으로: 글자는 둥근 한글 글꼴로: 기본 본문은 루트 `snapTheme()` 가 정하고, 크기·굵기를 정할 때는 시스템 `.font(.subheadline)` 대신 `.font(.snap(.subheadline, weight:))`(굵기는 시스템 때 굵기보다 자리로: R 본문·B 작은 제목·버튼·배지, 시스템 `.headline` 자리도 B·EB 화면 큰 제목·큰 숫자·도장. 바뀌며 굴러가는 수·D-n·금액·순번·큰 개수는 `.font(.snapNumber(_:weight:))`, 한글이 섞이면 `Text.snapNumbered(_:style:weight:)`(문장 속 멈춘 수·날짜는 `Font.snap`), 바코드 번호처럼 옮겨 적는 코드만 시스템 monospaced), 색은 `SnapColor`(글자는 `accent`·`onAccent`·`ink`·`inkSecondary`·`lilacText`·`danger`, `rose`·`lilac`·`butter`·`sheen` 은 면·장식만), 버튼은 `.snapPrimary`·`.snapSecondary`, 목록은 `SnapList`, 카드는 `snapCard()`(카드색·모서리 20, 강조 카드는 `SnapColor.blush`), push 되는 화면 루트에 `.snapScreenBackground()`, 그림은 클레이 그림(`Resources/Clay.xcassets`, 원래 색으로 그려 tint 를 받지 않는다): 카테고리 아이콘은 `SnapGlyph`(`ImageCategory.glyph`, `SnapIcon`·`IconTile`. 잠금 화면 위젯 단색은 같은 모양의 벡터 `SnapIcon(_:style: .monochrome)`), 상태·정보·버튼 아이콘은 `SnapSymbol`(라벨은 `Label(_:snapSymbol:)`, 아이콘만은 `SnapSymbolIcon`), 고르기 체크 원은 `SnapCheckmark`, 툴바 버튼은 26pt 고정 크기 `SnapToolbarIcon`(`Label(_:toolbarIcon:)`. 늘어나는 그림을 툴바 라벨에 넣으면 둥근 버튼 대신 막대 전체로 펼쳐진다), 진행 막대는 `.progressViewStyle(.snap(_:))`(줄무늬를 얹은 채움도 트랙과 그래픽 대비 3:1 이상), 화면 전체 불러오기는 `SnapLoadingDots()`(버튼·줄 안의 작은 대기는 시스템 `ProgressView`), 새로 나타난 알약 버튼에 눈길을 끌 때는 `snapGlow()`, 카드 링크(`snapCard()` 를 입힌 `NavigationLink`·`Button`)는 `.buttonStyle(.snapCard)`(알약 버튼과 같은 눌림 반응 `SnapPress`: 작아졌다 스프링으로 돌아옴), 값이 바뀌는 개수·진행 수 글자는 `snapRollingNumber(_:)`, 목록 위 탭은 `SnapSegmentedTabs`(탭별 개수·선택 표시 미끄러짐), 화면에 처음 생기는 카드의 순서 등장은 `snapReveal(_:index:)`, 곧 다가오는 것의 반복 강조는 `snapPulse(_:)`, 상태가 바뀐 줄의 도장은 `SnapStamp`, 축하 장식은 `SnapSparkleBurst`, 보일 것이 없는 '없음' 빈 화면은 `StatusMessageView(empty:)`(사진 더미 그림 `SnapPhotoStack`, 문구는 "~요" 말투. 오류·사진 상태 안내는 `StatusMessageView(_:symbol:)`), 앱 마크는 `SnapPhotoStack(.appMark)`, 목록 줄 밀기 단추 tint 는 `SnapColor.swipeUse`·`swipeRestore`(시스템이 흰 글자로 그린다). 반복 애니메이션은 동작 줄이기(`accessibilityReduceMotion`)면 멈추고(눌림은 크기 대신 흐려짐, 숫자는 바로 바뀜, 등장·도장·전환은 투명도만, 반짝이는 생략, 맥박·그림의 떠 있기·깜빡임은 멈춤) 장식 그림은 VoiceOver 에서 숨긴다. 글자 조합은 라이트·다크 모두 대비 4.5:1 이상이고, 새 조합은 `SnapColorTests.textPairs` 에 더한다. 삭제 버튼은 `role: .destructive` 로 두면 알약 버튼은 경고색(`SnapColor.danger`)이 되고, 막대·툴바의 삭제 버튼은 `.foregroundStyle` 로 `SnapColor.danger`(비활성이면 `inkSecondary`)를 준다. 루트 `snapTheme()` 의 본문 글자색이 버튼 tint 를 덮으므로, 색을 정하지 않은 글자 버튼(`.borderless` 등)과 툴바 `Menu` 라벨(물려받은 글자색을 유리 툴바가 흰색으로 그린다)은 `.foregroundStyle(.tint)` 를 준다. SF Symbols 는 시스템이 단색으로 바꿔 그리는 자리(목록 줄 밀기 단추·메뉴 항목), 작은 조작 표시(chevron·링크 화살표·지도 위치 단추), SF Symbols 만 받는 곳(지도 `Marker`)에만 쓴다 | 앱 화면(Debug 기록 도구, Example 의 데모 조작 버튼, 바코드 크게 보기의 스캐너용 흰 바탕·검은 글자 제외)에서 시스템 색(`.red`·`.orange`·`Color.accentColor`)이나 색 값을 직접 쓰기, 카테고리를 SF Symbols 로 그리기, `.borderedProminent`·`.bordered`(다크·라이트에서 글자 대비 미달), 카드 링크에 `.buttonStyle(.plain)`(눌림 반응이 없다), 목록 탭에 시스템 segmented Picker(`.pickerStyle(.segmented)`) | `SnapColorTests`(대비) |
| Apple 데이터 프레임워크와 CoreLocation·MapKit 밖의 부수효과 없는 iOS 프레임워크(CoreGraphics·ImageIO 등)는 Core 를 포함한 모든 레이어에서 쓴다 | 의존 규칙을 지키려고 변환·재인코딩 같은 실행 비용을 들이기 | |
| 사용자에게 보이는 문구는 그 모듈의 `Resources/Localizable.xcstrings`(sourceLanguage `ko`, 키 = 한국어 원문, 모든 키에 ko·en 값)에 두고 `Text("…", bundle: .module)`·`String(localized: "…", bundle: .module)`·`AttributedString(localized: "…", bundle: .module)` 로 찾는다. 개수 단위는 en 복수형으로 둔다. DesignSystem 공개 컴포넌트는 호출하는 모듈이 번역한 `String` 을 받는다. Core 는 문구를 갖지 않는다(Core 의 한국어는 OCR 대조 값·닫힌 목록 고유명사라 번역하지 않는다). 문구가 아닌 한글 리터럴은 그 줄(또는 바로 윗줄)에 `// l10n-ignore: <이유>` (ARCHITECTURE §2 빌드 설정 현지화) | 사용자 문구를 `bundle:` 없이(`Text("…")`, `Button("…")`, `Label("…", systemImage:)` 처럼 Bundle.main 에서 찾는 판) 쓰기, `Text(verbatim:)`·`String` 을 돌려주는 속성·삼항식·`+` 이음으로 한국어 문구를 번역 경로 밖에 두기, 보간 안에 한국어 리터럴, 카탈로그에 ko 나 en 값 빠뜨리기, en 값에 한국어, Core 에 화면 문구 두기, 이유 없는 `l10n-ignore` | `make test` 의 `scripts/check-localization.py` (CI 포함. 대상 모듈 Library·Onboarding·ExpiryWidget·DesignSystem 만 본다). Core 에 화면 문구 두기는 리뷰 |
| 새 모듈은 `Module.swift` 의 enum(`Client`·`Feature`·`Shared`·`AppExtension`)과 `Project.client/feature/shared/appExtension` 템플릿으로 | 매니페스트에서 `Target` 을 직접 만들거나 빌드 설정을 덮어쓰기 | |

## 2. Swift / 동시성
| ✅ | ❌ |
|---|---|
| Model 은 `@MainActor @Observable final class` | `ObservableObject` / `@Published` (구 방식) |
| Client 프로토콜은 `Sendable`, 입출력도 `Sendable` 값 타입 | `@unchecked Sendable`, `nonisolated(unsafe)` 로 경고 숨기기 (불가피하면 이유를 주석으로) |
| 무거운 동기 작업(PhotoKit 조회, OCR)은 Impl 에서 `@concurrent` 로 메인 밖에서 | Model 에서 `Task.detached` 로 우회 |
| 에러는 Interface 에 도메인 에러 타입으로 정의해 던진다 | Feature 에 `PHPhotosError`, `VisionError` 같은 프레임워크 에러가 새어 나오기 |
| 강제 언래핑 대신 `guard let` / 기본값 | `!`, `try!` (테스트 제외) |
| 명시적 `self.` (SwiftFormat 이 자동 삽입) | |

## 3. 테스트
| ✅ | ❌ |
|---|---|
| Swift Testing(`import Testing`, `@Test("한국어 설명")`, `#expect`) | 새 테스트를 XCTest 로 작성 |
| Model 의 모든 public 이벤트 메서드에 테스트: Fake 주입 → 이벤트 호출 → 상태 검증. 위젯 Provider(Model 대신, ARCHITECTURE §1 예외)는 Fake 저장소 주입 → 타임라인 → entry·다시 읽기 시각 검증 | View 를 스냅샷/UI 테스트로만 검증 |
| Client Impl 은 순수 로직(매핑, 파싱)을 분리해 `@testable` 로 테스트. 여러 Client 결과를 받아 판단하는 규칙(규칙 분류, OCR 대상 판정, 여행 판정)과 저장된 OCR 줄에서 값을 찾는 추출(기프티콘 만료일·교환처, 영수증 가게·금액·통화·취소, 캡처 묶음의 쇼핑몰·브랜드·대화 앱·지역, 캡처 정보의 주소·송장·계좌번호)과 검색의 정규화·대조(`SearchQuery`·`SearchIndex`), 정리 후보(`CleanupCandidates`)·비슷한 사진 묶기(`SimilarPhotoGrouping`)·특징 벡터 거리(`ImageFeaturePrint`)·확보 용량 추정(`CleanupSizeEstimate`)·최근 스크린샷 기간(`CaptureInboxWindow`)·만료 임박 위젯의 날별 요약과 날의 시작(`ExpiryWidgetTimeline`)은 Core 순수 함수로 두고 테스트. 추출 테스트의 OCR 줄은 지어낸 텍스트로 쓴다(정확도 픽스처는 OCR 줄이 가려져 있다). 추출 규칙을 바꿔 같은 줄에서 다른 값이 나올 수 있으면 `GifticonExtractor.rulesVersion`(영수증은 `ReceiptExtractor.rulesVersion`, 캡처 묶음은 `CaptureGroupExtractor.rulesVersion`. 닫힌 목록에 몰·브랜드·문구·행정구역을 더하거나 빼도 올린다) 을 올린다(저장된 값을 인덱서가 다시 추출하게 한다, ARCHITECTURE §4 저장소. 캡처 정보 추출은 저장하지 않아 버전이 없다). 특징 벡터 요청(revision·`cropAndScaleAction` 같은 설정)이나 썸네일 요청 긴 변(`ImageLoader.thumbnailLength`)을 바꾸면 `ImageFeaturePrint.version` 을 올린다(저장된 벡터를 인덱서가 다시 계산한다. ImageAnalysis·PhotoLibrary 테스트가 두 부분을 자기 상수와 대조한다). 언어 모델 답을 원문과 대조해 받는 확인(분류 근거 `ModelCategoryPolicy`, 기프티콘 보강 `GifticonExtractor.filling`)도 Core 순수 함수로 두고 지어낸 OCR 줄로 테스트한다. 기프티콘 확인 규칙(`GifticonExtractor+Model.swift`)이나 기프티콘 요청(기프티콘 instructions, `GifticonFields` 의 `@Guide`, 두 요청이 함께 쓰는 입력 형식 `ClassifierPrompt.text`·글자 수 상한·생성 옵션)을 바꿔 같은 줄에서 다른 기프티콘 값이 나올 수 있으면 `GifticonExtractor.modelFillVersion` 을 올린다(분류 요청(분류 instructions, `InformationKinds`)만 바꾸면 올리지 않는다. 같은 변경으로 `GifticonExtractor.rulesVersion` 도 올리면 다시 추출할 때 보강 상태가 되돌려지므로 올리지 않는다)(옛 버전으로 보강한 값을 인덱서가 규칙 추출부터 다시 계산해 다시 보강하게 한다, ARCHITECTURE §4 저장소) | 실제 사진 보관함·권한 팝업에 의존하는 테스트 |
| OCR 대상 판정·규칙 분류 정확도는 Core `Tests/Fixtures/ClassificationSamples.json` 의 샘플로 회귀 테스트. 샘플은 이미지가 아니라 분류 입력(스크린샷·위치 여부·크기, 바코드 유무(1단계 바코드 확인에서 찾았을 때만 `asset.hasBarcode: true`. 내용은 없다. 키가 없으면 바코드 없음으로 판정하므로, 바코드 확인이 생기기 전(2026-10-29 전)에 기록한 샘플은 바코드가 있었어도 테스트가 OCR 대상 변화를 알리지 못한다. 그런 샘플이 의심되면 번호로 기록 모드로 다시 기록한다), Vision 라벨, OCR 줄)과 기대 카테고리다(Vision 분류는 시뮬레이터에서 돌지 않아 실기기에서 기록한다). 샘플은 Debug 기록 도구로 기록한다: 초안의 `predicted` 를 보고(보관함 전체 정확도 초안은 기록 화면의 '샘플 보기'에 번호 목록을 넣어 사진을 보고) `expected` 를 채우고 `predicted` 를 지운 뒤 이름을 설명형으로 바꾼다. 보관함 전체 정확도 모드로 기록한 초안은 OCR 대상이 아닌 샘플에 `ocrSkipped` 가 있다(그대로 픽스처에 둔다). 판정 규칙이 바뀌어 그 샘플이 OCR 대상이 되면 Core 테스트가 알리고, 기록 도구의 번호로 기록 모드로 그 번호를 다시 기록해 `text` 를 채우고 `ocrSkipped` 를 지운다(초안의 `asset`·라벨이 픽스처와 같은지 대조한다). 라벨은 0.01 이상까지 담고 테스트가 Core 기준으로 거른다. 원본이 기기에 있는 상태에서 기록한다(iCloud 대체 버전으로 읽은 샘플은 OCR 이 실제와 다를 수 있다). (시드 샘플: `ClassificationAccuracyTests` 머리 주석) 실제 사진에서 기록한 OCR 줄은 공백과 분류 키워드(`ClassificationRules` 키워드 표)만 남기고 모든 글자를 `○` 로 가린 뒤 커밋한다(이름·전화번호·주소·대화 내용·쿠폰·바코드 번호가 남지 않게). 영문 키워드는 분류기와 같게 낱말 경계에 있을 때만 남긴다(`RuleClassifier` 의 `KeywordLine`). 단, 한 줄 전체가 말풍선 시각(`chatTimestampPattern`, 예: "오후 3:12". 영어는 `englishChatTimestampPattern`, 예: "3:12 PM")인 줄은 대화 캡처 판정에 쓰이므로 그대로 둔다(보낸 시각만 남고 날짜·내용·이름은 없다). 한 줄 전체가 쿠폰 번호(`couponNumberPattern`, 예: "1234 - 5678 - 9012")인 줄은 기프티콘 판정에 쓰이므로 숫자만 `0` 으로 바꾸고 줄표·공백은 남긴다(번호 값은 남지 않는다. 끝에 붙어 읽힌 아이콘 글자는 가린다). 가리기는 `make mask-samples FILE=<초안>` 으로 한다(`scripts/mask-samples.py`. 키워드와 시각·쿠폰 번호 패턴을 `ClassificationRules.swift` 에서 읽고, 결과를 `<초안>-masked.json` 에 픽스처 형식으로 쓴다). 키워드 표에서 키워드를 지우면 픽스처에 남아 있던 그 글자도 가려야 하므로 `make test-scripts` 가 실패하고 달라진 샘플 이름을 보인다. 그 샘플만 스크립트로 다시 가려 `text` 를 바꾼다(픽스처 전체를 다시 가리면 시드 샘플도 가려진다). 키워드를 더하면 이미 가린 샘플에서는 그 글자가 `○` 로 지워져 있어 테스트가 알리지 못한다. 원문에 새 키워드가 있었을 것 같은 샘플은 기록 도구의 번호로 기록 모드로 다시 기록해 다시 가린다 | 이미지 파일, 위치 좌표, 가리지 않은 OCR 텍스트를 픽스처로 커밋 (레포가 공개다) |
| Foundation Models 는 모델 답을 받는 쪽의 확인(Core 순수 함수 테스트, 위 행)과 Impl 순수 로직(프롬프트·답 변환·오류 변환, `@testable`)으로 테스트한다. iOS 27 SDK 에만 있는 오류 타입의 변환 테스트는 `#if compiler(>=6.4)` 안에 있어 iOS 27 SDK 로컬 `make test` 에서만 돌고, CI(iOS 26 SDK)에서는 컴파일되지 않는다. 모델 답의 품질은 정확도 측정 작업에서 본다 | 실제 모델을 부르는 자동 테스트(`make test` 의 시뮬레이터는 `SystemLanguageModel.default.availability` 가 `.available` 인데 요청이 모두 실패한다. Xcode 27.1, iOS 27.0·27.1 시뮬레이터, macOS 26.6 에서 확인), `.enabled(if: isAvailable)` 로 조건부로 두기, CI 에서 모델 없다고 실패하는 테스트 |
| Vision 바코드 인식(`DetectBarcodesRequest`)은 Impl 순수 로직(결과 다듬기·종류 변환)과 취소로 테스트한다. 시뮬레이터에서는 인식기를 만들지 못하고(ARCHITECTURE §4 캡처 정보 추출) Client 테스트는 호스트 앱이 없어 실기기에서 돌 수 없으므로(`Tool-hosted testing is unavailable on device destinations`) 실제 인식은 자동 테스트가 없다. 실제 인식의 확인은 §5 "수동 확인" 행의 바코드 갈음을 따른다. 인덱서 1단계·기록 도구의 바코드 확인 경로(있음·없음·실패·취소·대상 아님)는 ImageAnalysis Fake 로 테스트한다. 인식한 바코드를 크게 보이는 다시 그리기·영역 자르기(Core `BarcodeImageRenderer`)는 부수효과 없는 Core 순수 함수라 시뮬레이터에서 테스트한다 | 어디서도 돌지 않는 실제 인식 테스트(시뮬레이터에서 건너뛰는 `.enabled(if:)`)를 두기 |
| Vision 특징 벡터(`VNGenerateImageFeaturePrintRequest`)는 Impl 순수 로직(결과 변환)·시뮬레이터 경로(쓸 수 없음·즉시 실패·취소)·버전 대조로 테스트한다. 시뮬레이터에서는 요청이 실패하거나 멈추거나 모든 사진에 같은 벡터를 주므로(ARCHITECTURE §4 정리 도우미) Impl 이 시뮬레이터에서 부르지 않고, 실제 벡터와 묶음은 §5 "수동 확인"의 실기기 확인으로 본다. 묶기 규칙·거리는 지어낸 벡터로 Core 에서 테스트한다. 시한 차단의 앞·뒤 판정(앞 면제 포함)은 값 타입 `FeaturePrintAvailability` 로 테스트한다. 분류·벡터 세션(ARCHITECTURE §4 인덱싱 분류 요청 재사용)은 순수 값(`VisionSessionSlot`: 만듦·쓰기·준비·버림·세대·시한 상한)과 직렬 실행 도우미(`VisionWorkQueue`: 차례·취소·시한(주입한 수동 스케줄러로 테스트가 터뜨린다)·버린 큐)와 세션 실패 판정(`VisionFailure.sessionReaction`)으로 테스트하고, 요청 설정(revision·자르기)은 요청을 만들어 보기만 한다(perform 하지 않음). 옛·새 API 결과 동등은 Mac 실험으로 확인했다(ARCHITECTURE §4 인덱싱) | 시뮬레이터에서 실제 벡터로 묶기를 확인하기, 시한 테스트에서 프로세스 전역 쓸 수 있음 값을 바꾸기, Impl 테스트에서 `ImageAnalysisClientImpl.appActivityChanged` 부르기(같은 전역을 바꾼다), Impl 테스트에서 세션 전역(`VisionSessions`)을 바꾸기 |
| 인덱서의 공유 실행기·BG 모드(ARCHITECTURE §4 인덱싱)는 Indexing Impl 을 Fake 로 조합해 테스트한다: 실행 하나(분석·저장이 한 번), 비활성이 되면 진행 중 저장이 끝난 뒤 손을 뗌, 비활성 중 진행률, BG 모드의 미룸·멈춤, 앱 활성 알림 시점, 분류할 수 없을 때의 1단계 미룸(ImageAnalysis Fake 의 뒤 분류 불가·앞뒤 분류 불가), BG 작업이 도는 실행에 붙을 때 최신 진행률을 먼저 받음. 저장소·Vision 이 취소에 늦게 응답하는 경우는 Task 취소에 응답하지 않는 문(테스트의 `StuckGate`)으로 흉내 낸다. BG 작업(BackgroundIndexing Impl)은 스케줄러·task·application·발열·미리 받기 대역을 주입해 등록·만료·완료·다시 예약 순서와 계속 처리 작업의 제출 결과(`.fail`·기본 자원)·진행 표시(진행률·문구 기록)·처리 작업과의 겹침을 테스트하고, 실제 BG 실행은 실기기에서 본다(시뮬레이터는 BG 처리·계속 처리를 지원하지 않아 제출이 `unavailable` 이다, §5 "수동 확인") | 실행기 테스트에서 Task 취소에 응답하는 기다림으로 "진행 중 저장이 끝난 뒤"를 확인하기(취소되면 바로 끝나 확인이 되지 않는다), 시뮬레이터에서 BG 작업 실행을 기대하기 |
| 테스트는 워크스페이스 스킴(`SnapSort-Workspace`, 테스트 언어 `ko`·지역 `KR`, `make test`·CI)으로 돌린다. 한국어 문구를 비교하는 테스트는 그대로 두고, 모듈마다 번들에 `ko.lproj`·`en.lproj` 가 있는지 테스트한다 (ARCHITECTURE §2 빌드 설정 현지화) | 한국어 비교 테스트를 영어로 바꿔 통과시키기, 모듈 스킴(시뮬레이터 언어를 따른다)의 결과로 통과를 판단하기 |
| 실패하는 테스트는 고친다 | 테스트 삭제·`.disabled` 로 통과시키기 (필요하면 먼저 합의) |
| 사용자와 합의해 미룬 알려진 오분류·누락은 원하는 동작을 `withKnownIssue("이유")` 로 감싸 남긴다(정확도 샘플은 `knownIssue` 필드에 이유를 적으면 테스트가 감싼다). 지울 시점(예: 정확도 측정 작업)을 주석에 적고(정확도 샘플은 JSON 이라 `knownIssue` 이유 문자열 끝에 ` — <지울 시점>에서 지운다` 로 적는다), PR 본문 "검증 · 리뷰"에 `합의(withKnownIssue): 이유, 지울 시점` 으로 적는다 (리뷰 지적의 처리가 아니다, §5 "리뷰 지적 처리"). 정확도 샘플의 `knownIssue` 도 `withKnownIssue` 하나로 본다(샘플 하나 = 항목 하나. 합의 줄은 `합의(withKnownIssue): <샘플 이름>: 이유, 지울 시점`) | 합의 없이 `withKnownIssue` 로 실패를 감추기 |

## 4. 개인정보 (제품의 핵심 약속)
| ✅ | ❌ | 강제 |
|---|---|---|
| 모든 분석은 기기 안에서 | `URLSession` 등 네트워크 코드 추가 (필요하면 사전 합의 후 별도 모듈) | `no_network` |
| Foundation Models 는 온디바이스 `SystemLanguageModel` 만 쓴다 | `PrivateCloudComputeLanguageModel` (프롬프트(OCR 텍스트)를 Apple 서버로 보낸다. 문자열로 이름을 쓰는 것도 막는다) | `no_private_cloud_compute` |
| 장소 이름 변환·지도 표시는 Apple 시스템 서비스(MapKit `MKReverseGeocodingRequest`·`Map`)로, 위치 좌표(지오코딩은 언어·지역 설정인 로캘도)만 넘긴다(지도 표시는 사용자가 지도를 움직이면 그 영역의 지도 요청도). 앱이 닫혀 있거나 뒤에 있을 때의 BG 작업(처리·계속 처리)도 보내는 것은 미리 받기의 여행 반올림 중심점(과 로캘)뿐이다(ARCHITECTURE §4 위치·지도 원칙 ①). OCR 로 읽은 주소는 사용자가 누를 때만 지도 앱으로 넘긴다 | 사진·OCR 텍스트를 사용자 동작 없이 자동으로 외부로 보내기, 서드파티 지도·지오코딩 SDK, deprecated `CLGeocoder` | |
| OCR 로 읽은 주소는 문자열 그대로 지도 앱에 넘긴다(Map Client `openInMaps(address:)`, 앱이 주소를 지오코딩하지 않는다). 송장·계좌번호는 이 기기에서만 붙여 넣게 복사한다(Pasteboard Client, `localOnly`, 만료 시간 없음) | 주소를 앱이 지오코딩하거나 지도 SDK 로 넘기기, 복사한 번호를 Universal Clipboard 로 다른 기기에 넘기기 | 리뷰 |
| Debug 빌드 전용 개발 도구(기록 도구 `SampleRecorderFeature`)의 결과 파일(OCR 텍스트 포함)은 사용자가 공유 시트로 직접 옮긴다. AirDrop 이나 '파일에 저장'의 '나의 iPhone' 위치로만. 기록 도구는 Release 에 넣지 않는다(ARCHITECTURE §2). 공유 시트에서 공개 상수가 있는 시스템 대상(메일·메시지·복사 등)과 Apple 앱 공유 확장(메모·미리 알림·Freeform. 비공개 식별자라 빠지지 않을 수 있다)은 코드로 뺀다(`ShareExclusions`). 그 밖의 대상(서드파티 앱)과 '파일에 저장'의 iCloud Drive 위치는 막지 못해 화면 안내로 둔다. 샘플 보기로 본 사진은 화면에만 보이고 파일·공유를 만들지 않는다 | 기록 파일을 메시지·메일·iCloud Drive 등 클라우드로 보내기, 기록 도구를 Release 에 포함, 가리지 않은 기록 파일 커밋 | 리뷰, `.gitignore`, 공유 시트 제외 목록 |
| 위젯(홈·잠금 화면)에는 개수·D-day·상태 문구만 (잠금 화면에 보인다). 계속 처리 작업의 시스템 진행 화면(잠금 화면·다이내믹 아일랜드)도 개수와 고정 문구만(ARCHITECTURE §4 인덱싱) | 위젯·시스템 진행 화면에 교환처·OCR 텍스트·썸네일·사진 식별자·카테고리·장소 이름 넣기, 위젯 코드에서 로그 남기기 | 리뷰 |
| 로그에는 개수·소요 시간·카테고리 같은 메타데이터만 (예: BG 작업의 Debug 수치 로그는 `#if DEBUG` 안에서 정수·고정 문자열만 남기고 정수·고정 문자열(코드에 쓴 상수)에만 `privacy: .public` 을 단다, ARCHITECTURE §4 인덱싱) | OCR 텍스트, 검색어(검색 필드 글자)와 검색 결과, 기프티콘 번호, 바코드 내용, 주소, 영수증 가게 이름·금액, 쇼핑몰·브랜드·대화 앱·지역, 사진 식별자, 위치 좌표, 장소 이름, 특징 벡터를 `print`/`Logger` 로 출력 | |
| 스토어 스크린샷은 Library Example 의 스토어 시나리오(`-scenario storeScreenshots`)로만 만든다: 사진은 코드로 그린 그림, 교환처는 가상 브랜드, 쿠폰 번호·바코드 값은 지어낸 값이다(`make store-screenshots`, ARCHITECTURE §2 빌드 설정 출시). 스토어 정보·스크린샷은 언어마다(`fastlane/metadata/ko`·`en-US`, `fastlane/screenshots/ko`·`en-US`) 같은 구성·같은 사실로 두고, en-US 스크린샷 데이터는 미국풍 가상 이름(브랜드·몰·가게)과 실제 미국 지명이다. 스토어 문구(이름·부제·키워드·홍보 문구·설명·캡션)와 지원 페이지(`site/support/index.html`·`site/support/en/index.html`)는 '기프티콘' 대신 '모바일 쿠폰'·'쿠폰'(영어는 'gifticon' 대신 'mobile coupon'·'coupon'·'gift card'·'voucher')을 쓰고, 개인정보 설명은 처리방침과 같은 뜻으로 쓴다(앱 화면의 카테고리 이름은 그대로라 스크린샷에 보여도 된다) | 스토어 스크린샷·문구·지원 페이지(모두 공개)에 실제 사진, 실제 쿠폰 번호·바코드, 실제 주소·전화·계좌, 위치 좌표, 실제 브랜드 이름·로고 넣기, 키워드에 상표·경쟁 앱 이름, 구현되지 않은 기능 적기 | 리뷰(스크린샷은 눈 확인), `scripts/check-store-metadata.py`(언어별 글자·바이트 한도, 키워드 중복, '기프티콘'·'gifticon') |
| 기기 밖으로 가는 것(대상·값·시점), 저장 위치·백업, 권한 요청 시점, Required Reason API 사용을 바꾸면 개인정보 처리방침(`site/privacy/index.html` 과 영어판 `site/privacy/en/index.html`, 같은 시행일 포함)과 `PrivacyInfo.xcprivacy` 를 같은 PR 에서 고친다(ARCHITECTURE §2 빌드 설정·§4 개인정보 처리방침) | 처리방침·매니페스트가 실제 동작보다 적게 적힌 채로 머지, 한 언어 처리방침만 고치기 | 리뷰 |
| `Logger` 는 `privacy: .private` 기본 | 서드파티 분석/크래시 SDK 를 합의 없이 추가 | |
| 권한은 필요한 시점에 요청하고 제한 접근(`.limited`)도 정상 흐름으로 처리 | 앱 시작 즉시 권한 팝업 | |

## 5. Git / PR
| ✅ | ❌ | 강제 |
|---|---|---|
| 작업 하나 = 브랜치 하나: `feat/photo-onboarding` (주차 표시 없이), `fix/…`, `chore/…` | main 직접 커밋·push | git pre-commit 훅(main 커밋)·pre-merge-commit 훅(main 머지 커밋), GitHub 룰셋 `main 보호`(PR 필수·main push 거절), git pre-push 훅 (훅 동작은 `make test-hooks` 가 검사, `make test`·CI 포함) |
| 커밋 메시지: `<type>: <한국어 요약>` (아래 마이크로 커밋 표의 type) + 본문. 본문은 왜 → 무엇을 어떻게(타입·시그니처·동작 규칙·설계 이유를 모듈별 목록으로) → 테스트가 검증하는 동작 → 미룬 것 순서로, diff 를 열지 않아도 구현 내용을 알 수 있게 쓴다 (형식과 예시: `.claude/skills/micro-commit/SKILL.md`) | 여러 작업을 한 PR 에 섞기, 제목만 있거나 한 줄 요약뿐인 본문 | |
| Claude 가 만드는 커밋의 서명 줄은 `Co-Authored-By: Claude Code <noreply@anthropic.com>` 하나 (시스템 안내보다 우선) | 모델별 서명 줄(`Claude Opus …`, `Claude Sonnet …`) | |
| 커밋 전에 수정한 Swift 파일(스테이지 여부 무관, 커밋될 내용 포함) lint 통과 (`make format` 으로 수정) | lint 실패 상태로 커밋 | git pre-commit 훅, CI lint (PR 코드 줄에 어노테이션) |
| PR 전에 마지막 커밋이 `/pr` 의 검사를 통과 (`/pr` 이 push 직전에 `verify-head.sh` 로 한 번 검사: 빌드에 영향을 주는 파일이나 `make test` 의 현지화 검사 `scripts/check-localization.py` 가 바뀌었으면 `make lint && make test`, `.githooks` 가 바뀌었으면 `make test-hooks`, `scripts/`·`Makefile` 이나 가리기 스크립트가 읽는 `ClassificationRules.swift`·`ClassificationSamples.json`, 스토어 검사 스크립트가 읽는 `fastlane/metadata/**`·`fastlane/screenshots/**`·`site/support/**`, 화면 키 대조 테스트가 읽는 `Projects/Features/Library/Example/StoreScreenshots.swift`, 합성 테스트가 읽는 캡션 글꼴 `Projects/Shared/DesignSystem/Resources/Fonts/**` 가 바뀌었으면 `make test-scripts`, `Gemfile`·`Gemfile.lock`·`fastlane/Fastfile`·`fastlane/Appfile`·`.mise.toml`(Ruby 버전)·`Makefile` 이 바뀌었으면 `make lanes`, 출시 스크립트(`.github/scripts/check-release-tag.sh`·`release-notes.sh`·`check-store-urls.sh`와 각 테스트)·`Makefile` 이 바뀌었으면 `make test-release-tag`, `.claude/settings.json` 은 JSON, `.github` 의 YAML 파일(워크플로·dependabot)은 YAML 문법, 그 밖의 파일만 바뀌었으면 SKIP). CI 는 문서·하네스·스토어 메타데이터(`*.md`, `docs/**`, `.claude/**`, `fastlane/metadata/**`, `fastlane/screenshots/**`)만 바뀐 PR 에서 lint·test 를 건너뛴다 | CI 실패 상태로 머지 | GitHub 룰셋 필수 체크 `ci-result` (lint·test 결과를 모은 잡) |
| UI 변경은 PR 에 스크린샷(선택) | force push 로 main 이력 변경 | settings deny |
| **수동 확인** (DEVELOPMENT_PLAN 완료 기준): Feature(Sources·Example)가 바뀌면 Example 앱에서 주요 상태(정상/빈 상태/권한 거부/오류)를 한국어·영어 둘 다(실행 인자 `-AppleLanguages (ko)`·`(en)`), Client Impl 이나 App·Extension(위젯 조립 지점)이 바뀌면 실기기에서 바뀐 흐름을(PhotoKit·Vision·Foundation Models 는 시뮬레이터와 동작이 다를 수 있다. 위젯은 잠금 화면 표시와 업데이트 설치 때 저장소 옮기기를 본다) 사용자가 머지 전에 확인한다. Foundation Models 는 시뮬레이터에서 응답하지 않으므로(§3), 지원 기기가 없으면 실기기에서는 모델을 쓸 수 없을 때의 폴백 경로를 보고, 모델 경로는 Mac 에서 Impl 과 같은 instructions·출력 형식·옵션으로 돌린 스크립트 결과로 갈음한다(PR 본문에 결과와 갈음한 사실을 적는다). Vision 바코드 인식(§3)은 시뮬레이터에서 돌지 않고 Client 테스트는 실기기에서 돌 수 없으므로, 그 값을 쓰는 화면이 아직 없는 PR 은 Mac 에서 같은 요청을 돌린 결과로 갈음하고 실기기 확인은 그 값을 쓰는 화면 작업의 머지 전 확인에서 한다(PR 본문에 결과와 갈음한 사실을 적는다). 화면 밝기, 클립보드(다른 기기로 넘어가는지), 지도 앱 열기, 설정 앱 열기처럼 시뮬레이터에서 동작이 다르거나 확인할 수 없는 시스템 동작은 그 값을 쓰는 PR 의 머지 전 실기기 확인에서 본다. Release 에서 기록 도구가 빠졌는지(ARCHITECTURE §2 Debug 전용 Feature)는 명령으로 판정되므로 Claude 가 수용 확인(§6)으로 실행한다 | 해당하는 수동 확인 없이 머지 | 머지 전 확인 (사용자) |
| **덮어쓰기 push**: 원격 브랜치에만 있는 커밋을 덮어쓰는 push 는 사용자가 직접 한다: `git log --oneline HEAD..origin/<브랜치>` 로 덮어쓸 커밋을 확인한 뒤 `git push --force-with-lease=<브랜치>:<확인한 원격 커밋> -u origin HEAD`. `/pr` 은 force push 하지 않고, 원격과 어긋나면 그 커밋 목록을 보이고 멈춘다 | 확인 없이 `--force`, 값 없는 `--force-with-lease` (확인 뒤 다시 fetch 되면 확인하지 않은 원격 커밋을 지운다) | `/pr` 스킬 규칙 (settings deny 는 `git push --force`·`git push -f` 로 시작하는 명령만 막고, 플래그가 뒤에 오는 명령과 `--force-with-lease` 는 막지 않는다) |
| **CI 리뷰 갈음 PR**: 브랜치가 `.github/workflows/claude-review.yml` 을 바꿔 현재 main 과 다른 PR 은 `claude-code-action` 의 워크플로 검증(main 의 파일과 같아야 한다)에 걸려 리뷰를 건너뛰고(로그 `Workflow validation failed`) `review` 체크는 통과로 보인다. 이런 PR 은 CI 리뷰를 로컬 `/arch-review` 로 갈음하고 본문에 적는다 | CI 리뷰 갈음 PR 을 `review` 체크 통과만 보고 CI 리뷰를 받은 것으로 머지하기 | `/pr` 사전 확인 |
| 머지는 **Merge commit** (마이크로 커밋을 브랜치에서 만든 hash 그대로 main 에 남긴다. PR 단위로 보려면 `git log --first-parent`) | Squash merge (커밋 단위가 사라진다), Rebase merge (GitHub 이 커밋을 다시 만들어 hash 가 바뀐다) | GitHub 룰셋 (`merge` 만 허용) |
| **태그 출시**: 출시(태그 push·`make release`·`gh workflow run Release`)는 **사용자가 지시할 때만** 한다. main 에 머지된 커밋에 `vX.Y.Z` 태그를 push 하면 `release.yml` 이 그 버전을 App Store Connect 에 올려 심사 제출하고, 통과하면 자동 공개한다 (흐름: ARCHITECTURE §2 빌드 설정 출시). 같은 실행이 GitHub Release 노트(Claude 가 PR 본문으로 쓴 기능 요약 + 이전 출시 태그 이후 머지된 PR 목록)도 게시하고, 이미 있으면 덮어쓴다(손으로 고친 노트도 Re-run 에서 덮인다). 리허설(`submit=false`)은 노트를 만들지 않는다. 노트 잡(`notes-summary`·`notes`)만 실패하고 release 잡은 성공했으면 실행 전체를 Re-run 하지 말고 Re-run failed jobs 로 노트 잡만 다시 돌린다(release 잡을 다시 돌리면 심사 중인 버전에 Re-run 이 된다). 잡은 성공했지만 요약을 만들지 못해 대체 문구로 게시됐으면(실행 요약의 경고, 토큰 만료 등) 원인을 고친 뒤 `notes-summary` 잡 하나만 Re-run 한다(그 잡에 기대는 `notes` 도 다시 돌고 release 잡은 돌지 않는다). 업데이트 버전(이미 판매 중인 버전이 있을 때)은 태그 전 PR 에서 모든 언어 폴더의 `fastlane/metadata/<언어>/release_notes.txt`(ko·en-US)를 그 버전 내용으로 고친다 (어느 언어든 파일이 없거나 비면 lane 이 빌드 전에 멈추지만, 지난 버전 내용인지는 보지 못한다). 화면(UI)이 바뀌어 스토어 스크린샷과 달라지면 태그 전 PR 에서 `make store-screenshots` 로 두 언어 모두 다시 만들어 커밋한다(업로드가 덮어쓰기라 레포의 언어별 6장이 App Store Connect 의 그 언어 스크린샷 전부를 대신한다. 언어 폴더·장 수·크기가 틀리면 lane 이 빌드 전에 멈춘다). 업로드까지만 하는 리허설은 `gh workflow run Release --ref main -f version=X.Y.Z -f submit=false`. 리허설이 지나지 않는 경로(App Store Connect 처리 대기·심사 제출·제출 확인)는 첫 실제 태그에서 처음 돌므로 첫 출시는 실행을 끝까지 지켜본다. 실패하면: 고칠 것이 레포 밖(Secrets·App Store Connect·Pages 배포. check 잡의 스토어 URL 확인이 실패하면 `gh workflow run Pages` 로 다시 배포)이면 같은 실행을 Re-run(스크린샷 삭제·업로드 중 실패도 같다: 스크린샷이 일부 지워진 채일 수 있고 Re-run 이 다시 지우고 올린다), 레포를 고쳐야 하면 원격 태그를 지우고(`git push origin :refs/tags/vX.Y.Z`) 고친 PR 이 머지된 main 커밋에 같은 태그, 그 버전이 이미 승인·공개됐으면 새 버전 태그 | 기능 브랜치 커밋에 태그, 형식이 틀린 태그(`v1.0`, `1.0.0`, `v1.0.0-rc.1`), 로컬에서 심사 제출(`RELEASE_SUBMIT=true`), 심사 중인 버전에 Re-run, 지시 없이 출시 실행 | `release.yml` check 잡(`.github/scripts/check-release-tag.sh`: 형식·main 포함. `.github/scripts/check-store-urls.sh`: 스토어 처리방침·지원 URL 이 200, 빌드 전. Release 노트 PR 목록은 `.github/scripts/release-notes.sh`. 스크립트 테스트 `make test-release-tag` 는 `make test`·CI 포함), Fastfile 의 `GITHUB_ACTIONS` 검사(로컬 심사 제출 차단). 지시할 때만 출시는 리뷰 |
| | `.xcodeproj` / `.xcworkspace` 커밋 | `.gitignore` |

### 리뷰 기준
리뷰어(로컬 `/arch-review`, CI Claude 리뷰, 사용자가 요청한 그 밖의 리뷰)는 무엇을 어떤 심각도로 지적할지 이 절로 정한다. `/arch-review` 의 점검 항목(어디를 볼지)은 그 스킬의 "2. 점검 항목 (우선순위 순)"에 있다. 스킬과 CI 리뷰 프롬프트(`.github/workflows/claude-review.yml`)에 이 절과 다르게 적힌 곳이 있으면 이 절이 우선하고, 그 줄은 §6 에 따라 참조로 바꾼다.

- 범위: 이번 변경분(PR 이면 `origin/main...HEAD`, 커밋 전이면 커밋되지 않은 변경 포함)과 그 변경이 영향을 주는 곳. 변경분 밖에 원래 있던 문제는 지적 표에 넣지 않고 `범위 밖` 으로 따로 보고한다. 작업 범위(In/Out, §6)는 PR 이면 본문 "범위" 절, 로컬 `/arch-review` 면 부르는 쪽이 넘긴 인자이고, 없으면 Out 이 없다. Out 에 든 기능·흐름·보호가 없다는 지적도 `범위 밖` 으로 보고한다. 변경분이 만든 동작이 틀린 것은 Out 에 든 흐름이어도 범위 안이다 (드문 경우면 🟡).
- 문서 범위: `docs/`, `README.md`, `CLAUDE.md`, `.claude/skills`, `.claude/hooks`·`.githooks`·`.github/scripts` 의 주석, `.github` 의 PR 템플릿과 워크플로(프롬프트·주석), `.swiftlint.yml` custom_rules 의 `message`, `Makefile`·`fastlane/Fastfile` 주석, 코드의 문서 주석, 게시 페이지 `site/`(개인정보 처리방침 본문).
- 이번 변경과 관련된 문서 줄: 바뀐 줄, 그리고 바뀐 동작·규칙을 설명하는 줄. 바뀐 식별자와 바뀐 규칙의 핵심 문구로 문서 범위를 검색해 찾는다.
- 문서 불일치: 같은 동작이나 규칙을 서로 다르게 설명하는 것. 사실(값·이름·동작·명령·절차)이 다르면 사실 불일치, 같은 사실을 다른 말로 쓴 것은 표현 차이다. 규칙을 다시 적지 않고 절을 가리키기만 하는 줄은 불일치가 아니다.
- 드문 경우: 발생 조건이 정상 흐름에서 생기지 않는 것. 정상 흐름은 앱이면 사용자가 보통 하는 조작과 사용자 조작이나 기기·계정 상태만으로 생기는 실패(권한 거부·제한 접근, 빈 결과, 저장 공간 부족, iCloud 에만 있는 원본), 문서·하네스면 문서·스킬이 정한 절차와 장치가 막으려는 실수(위협 모델)다. 드문 타이밍, 그 실수가 장치를 거치지 않는 드문 경로(예: main 에서 `git cherry-pick`·`git revert` 로 만든 커밋)로 오는 것, 의도적 우회, 가상의 입력, 정해진 설정(`make bootstrap` 등)을 건너뛴 환경이 드문 경우다.
- 🔴 필수: 버그, 동시성 오류, ARCHITECTURE·이 문서의 규칙 위반(§3 테스트 누락은 🟡), 개인정보 위반, 실패해도 통과하는 경로(fail-open. 그렇게 되는 재현(명령·절차)을 들 수 있을 때), 함께 지킬 수 없는 규칙(실제로 부딪히는 흐름을 들 수 있을 때), 이번 변경과 관련된 문서의 사실 불일치. 단 드문 경우에서만 생기는 지적은 데이터 손실·잘못된 저장, 개인정보(§4), 사용자가 회복할 수 없는 상태가 아니면 🟡 이다.
- 🟡 권장: 드문 경우에서만 생기는 🔴 항목, 문서의 표현 차이, §3 이 요구하는 테스트 누락, 테스트 보강, 이름, 그 밖의 개선. 등급은 보류 기준에 맞추려고 낮추지 않는다.
- 모든 지적의 "문제"에는 발생 조건(어떤 흐름·타이밍에서, 드문 경우인지)과 사용자 영향(보이거나 남는 것이 바뀌는지, 저절로 회복되는지)을 적는다.
- 지적하지 않는 것: lint·format 으로 잡히는 스타일, 취향 차이, 합의 여부만을 근거로 한 새 `withKnownIssue` (리뷰어는 대화 속 합의를 모른다. 확인은 `/pr` 이 한다. 이유·지울 시점(주석. 정확도 샘플은 이유 문자열 끝)이 없는 것처럼 다른 근거가 있으면 그 근거로 지적한다).
- 리뷰어는 처리(아래 "리뷰 지적 처리")를 정하지 않는다.

### 리뷰 지적 처리
리뷰 지적은 고치는 것이 기본이다. 처리는 아래 네 가지이고 사용자가 정한다 (`/pr` 이 추천한다). 처리에 쓰는 심각도는 위 "리뷰 기준"의 정의로 판단한다 (§3 이 요구하는 테스트 누락뿐인 지적은 🟡). 리뷰어 표시가 더 높으면 그 근거(어느 🔴 항목에 든다는 주장과 발생 조건)가 사실인지 파일:줄이나 실행 결과로 확인한다. 드문 경우인지는 발생 조건이 정상 흐름("리뷰 기준")에서 생기는지로 본다. 사실이면 그 높은 등급이고, 틀리면 반박 근거를 보이고 정의의 등급으로 처리한다. 등급의 근거가 틀린 것만으로는 기각하지 않는다 (기각은 지적의 전제가 틀릴 때다). 🔴 필수는 반영·기각·범위 밖으로만 처리한다.

| 처리 | 쓸 수 있는 지적 | 기록 형식 |
|---|---|---|
| 반영 | 모두. 사용자가 고치기로 정하면 정해진다. 고쳤는지는 다시 도는 리뷰가 본다 (아래 "같은 지적") | 본문에 적지 않는다. CI 지적의 GitHub 답은 `반영: 무엇을 어떻게` |
| 보류 | 🟡 중 아래 기준 하나에 맞고 "보류할 수 없다"에 들지 않는 지적 | `보류(기준 k: 이유)`. 기준 3 이면 `보류(기준 3: 이유, 후속: 무엇)` |
| 기각 | 전제가 사실과 다른 지적 (🔴 포함). 파일:줄이나 실행 결과로 그 전제를 반박할 수 있을 때만. 합의 여부만을 근거로 한 `withKnownIssue` 지적은 사용자가 합의를 확인하면 기각이다 (근거: 본문 합의 줄) | `기각(근거: 파일:줄, 실행 결과 또는 본문 합의 줄)` |
| 범위 밖 | 변경분 밖에 원래 있던 문제, Out 에 든 기능·흐름·보호가 없다는 지적 ("리뷰 기준"의 범위) | `범위 밖(후속: 무엇)`. 🔴 에 해당하면 후속은 별도 `fix/…` 브랜치다 (Out 이어도 같다). Out 에 든 🟡 는 후속이 없으면 `범위 밖(Out)` |

본문 처리 줄은 고치지 않고 남긴 지적(보류·기각·범위 밖)만 리뷰어가 어느 지적의 처리인지 읽을 수 있게 `<지적 요약>: <기록 형식>` 으로 쓴다. GitHub 답은 지적마다 기록 형식으로 시작한다 (요약-only 지적은 그 지적을 인용한 줄 다음 줄부터). 리뷰어 표시보다 낮은 등급으로 처리한 지적은 기록 뒤에 `(등급 🟡: 표시 근거를 반박하는 파일:줄·실행 결과, 또는 드문 발생 조건)` 를 붙인다.

| 기준 | 보류할 수 있는 지적 | 예 |
|---|---|---|
| 기준 1 | 동작·사용자 영향 없음: 사용자가 보거나 남는 것이 바뀌지 않는다. 앱은 화면·저장 결과·알림, 문서·하네스는 에이전트가 하는 일(멈춤·진행·실행하는 명령)과 남기는 기록(커밋·PR 본문·GitHub 답)이다 (다음 진입·이벤트에서 덮이는 내부 상태 포함) | 화면이 사라진 뒤 남는 상태 값 |
| 기준 2 | 드문 경우에서만 생긴다 ("리뷰 기준"의 드문 경우. 드물어서 🟡 가 된 🔴 항목 포함) | 빠른 재진입 직후 지난 안내가 잠깐 보임, main 에서 `git cherry-pick`·`git revert` 로 만든 커밋이 pre-commit 을 거치지 않음 |
| 기준 3 | 고치는 비용이 PR 범위를 넘음: Interface 변경, Fake 확장 같은 별도 작업이 필요하다 | 도중 실패를 흉내 내는 Fake 가 필요한 테스트 |

보류할 수 없다 (권장이어도 보류하지 않는다. 반영이나 위 표에서 쓸 수 있는 다른 처리를 쓴다):
- 🔴 필수 전부 (처리는 위 첫 문단)
- 데이터 손실·잘못된 저장, 개인정보 (§4)
- 사용자가 회복할 수 없는 상태 (다시 시도가 계속 반응하지 않음, 앱을 다시 켜기 전까지 틀린 화면)
- 흔한 사용 흐름(첫 실행, iCloud 저장 공간 최적화 등)에서 보이는 문제

위 "보류할 수 없다"와 아래 §3 테스트 누락에 걸리지 않는 기준 2 지적은 처음 올라왔을 때부터 보류를 추천한다 (위 "고치는 것이 기본"의 예외이고, 결정은 사용자가 한다). 단 날짜·만료일을 틀리게 계산하는 지적은 드문 경우여도 보류를 추천하지 않고 고치기를 추천하며, 같은 종류를 한 번에 고친 뒤 다시 리뷰한다 (틀린 날짜를 저장하면 드문 경우여도 🔴 이라 보류할 수 없다, "리뷰 기준"). 날짜 값은 맞고 드문 상황에서 표시만 달라지는 지적은 보류(기준 2)를 추천한다.

§3 표가 요구하는 테스트의 누락(예: Model 이벤트 메서드, Client Impl 순수 로직, Core 규칙 함수)은 기준 3 으로만 보류할 수 있다 (기준 1·2 불가).

같은 지적: 고칠 대상(파일과 절·함수)과 전제(지적이 사실이라고 본 것)가 같으면 같은 지적이다. 줄 번호·표현이 달라도 같다. 이 대화에서 이미 정한 지적이 다시 올라오면 그 결정을 따르고 다시 묻지 않는다. 고치기로 정했는데 정한 뒤에 돈 리뷰(그 뒤 `/pr` 의 `/arch-review`, 그 뒤 push 한 head 의 CI 리뷰)에 또 올라오거나, 결정 근거를 반박하는 새 사실(다른 파일:줄, 새 발생 조건)이 함께 왔거나, 사용자가 원하면 다시 정한다. 다른 대화(새 세션)에서 정한 결정은 쓰지 않고 다시 정한다.

지적과 대응은 같은 곳에 둔다 (리뷰어가 읽는 소통 기록이다. `/pr` 은 이 대화에서 처리를 정한 지적에 답한다):
- CI 가 아닌 리뷰(로컬 `/arch-review`, 사용자가 요청한 다른 리뷰)의 지적: PR 본문 "검증 · 리뷰"의 처리 줄 (반영은 적지 않는다, 위 "본문 처리 줄")
- CI 리뷰 인라인 지적: 그 스레드에 Reply
- CI 리뷰 요약 코멘트에만 있는 지적: 그 요약 코멘트를 인용·링크하는 PR 코멘트

기록(본문 처리 줄·합의 줄, GitHub 답)은 덧붙이기만 한다. 이미 있는 줄과 답은 지우거나 고치지 않고, 같은 대화에서 이미 올린 기록은 다시 올리지 않는다. 기록은 소통용이고 `/pr` 은 이것으로 결정을 판정하지 않는다.

후속(기준 3 보류, 범위 밖)은 머지를 막지 않는다. 기록 줄에 적고, 머지 뒤에도 남도록 Claude 프로젝트 메모리에 옮긴다 (GitHub 이슈는 쓰지 않는다). 후속 작업이 끝났다고 사용자가 확인하면 메모리에서 지운다 (자동으로 지우지 않는다).

머지 전 확인 (머지하는 사용자가 본다): 마지막으로 push 한 head 의 CI 리뷰 요약(`## Claude 리뷰`)이 올라왔고(CI 리뷰 갈음 PR 은 로컬 `/arch-review`), 그 지적을 포함한 모든 리뷰 지적의 처리를 정하고 표의 기록 형식대로 기록했다. 해당하는 수동 확인(§5 표 "수동 확인" 행)을 마쳤다. 요약에 새 지적이 있으면 `/pr` 을 다시 실행해 처리한다. CI 리뷰가 실패했거나 돌지 않았으면 다시 돌릴지 이대로 머지할지 사용자가 정한다. 필수 체크 `ci-result`(lint·test)는 GitHub 룰셋이 따로 막는다. dependabot PR 은 CI 리뷰가 돌지 않으므로 `ci-result` 와 사용자 확인으로 머지한다.

### 마이크로 커밋
작업은 **역할별로 구현 → 검증**하고, 커밋은 **사용자가 지시할 때** 역할별로 나눠서 한다. 한 번에 몰아서 커밋하지 않는다.

| type | 역할 | 예 | 검증 항목 |
|---|---|---|---|
| `build` | 도구 버전, Tuist 템플릿, Makefile | `.mise.toml`, `Tuist/`, `Workspace.swift`, `Makefile`, `Gemfile`·`Gemfile.lock` | `make project` (+ `make test` 영향 시), `Gemfile`·`.mise.toml`(Ruby 버전) 은 `make lanes` |
| `feat` / `fix` / `refactor` | 코드 구현 (**해당 테스트 포함**) | `Projects/**` | `make lint && make test` |
| `test` | 기존 코드에 테스트만 추가 | `Projects/**/Tests` | `make test` |
| `style` | 포맷·lint 설정과 그에 따른 일괄 포맷 | `.swiftformat`, `.swiftlint.yml` | `make lint` |
| `ci` | GitHub Actions, PR 템플릿, dependabot, 출시 자동화 | `.github/**`, `fastlane/Fastfile`·`fastlane/Appfile` | YAML 문법, 참조하는 make 타깃·경로 존재, 출시 스크립트(태그 검사·Release 노트·스토어 URL 검사)는 `make test-release-tag`, Fastfile·Appfile 은 `make lanes` |
| `docs` | 문서, 게시 페이지(개인정보 처리방침), 스토어 메타데이터 | `docs/**`, `README.md`, `site/**`, `fastlane/metadata/**`·`fastlane/screenshots/**` | 링크·코드·경로가 실제와 일치. `fastlane/metadata/**`·`fastlane/screenshots/**`·`site/support/**` 는 `make test-scripts`(글자 수·금지어·스크린샷 세트 검사) |
| `chore` | 하네스(Claude Code, git 훅), 개발 스크립트 | `CLAUDE.md`, `.claude/**`, `.githooks/**`, `scripts/**` | `.claude/hooks` 는 입력 JSON 으로 직접 실행해 확인, `.githooks` 는 `make test-hooks`, `scripts/` 는 `make test-scripts` |

검증 항목 중 `make lint`·`make test`·`make test-hooks`·`make test-scripts`·`make lanes`·`make test-release-tag`·YAML·JSON 검사는 커밋마다 돌리지 않는다. `/micro-commit` 은 커밋만 하고, `/pr` 이 push 직전에 브랜치 마지막 커밋에서 한 번 돌린다 (`make test` 가 `make project` 를 포함한다). 커밋 뒤에 amend·rebase 를 해도 실제로 올릴 상태를 검사하기 위해서다. 이미 열린 PR 에 후속 커밋을 올릴 때도 `/pr` 로 push 한다 (원격 커밋을 덮어쓰는 push 는 §5 "덮어쓰기 push" 행대로 사용자가 직접 하고, 그 head 는 다음 `/pr` 이 검사한다). CI 는 `.claude/**` 만 바뀐 변경에서 lint·test 를 건너뛰고 settings.json 을 검사하지 않기 때문이다. 링크·경로 일치, Claude Code 훅(`.claude/hooks`) 직접 실행처럼 자동화되지 않은 확인은 구현할 때 한다.

- 커밋 하나 = 목적 하나. 요약에 "그리고"가 들어가면 나눈다. 모듈이 다른 변경(Core 값 타입과 Client Interface), 이동·추출 `refactor` 와 그 위의 `feat`, 목적이 다른 문서 행·절은 따로 커밋한다. 한 파일에 목적이 섞여 있어도 hunk 단위로 나눈다 (hunk 하나에 두 목적이 섞였거나, 새 파일이거나, 커밋될 내용 기준 lint 가 실패하면 한 커밋에 두고 `/micro-commit` 보고에 적는다).
- **의미 단위를 우선한다. 중간 커밋은 빌드가 깨질 수 있다.** 예를 들어 Client Interface + Fake 커밋 시점에는 Impl 소스가 없어 빌드되지 않을 수 있다. 중간 커밋을 빌드되게 맞추려고 여러 의미를 한 커밋에 합치지 않는다. 빌드·테스트가 보장되는 지점은 브랜치 마지막 커밋(`/pr` 이 검사)과 CI 를 통과한 머지 커밋뿐이다. 그래서 버그 원인은 `git bisect start --first-parent` 로 머지 커밋(PR) 단위로 찾고, 그 PR 안에서는 커밋 내용을 읽어 좁힌다 (중간 커밋은 bisect 대상이 아니다).
- 구현과 그 구현의 테스트는 같은 커밋에 넣는다 (테스트 없는 구현 커밋 금지).
- 순서는 의존 방향을 따른다 (빌드 보장이 아니라 읽는 순서를 위해): 도구·빌드 → 코드 → lint 설정 → CI → 문서 → 하네스. 단, `git mv` 로 이미 스테이지된 내용 그대로의 이동은 맨 앞에 한 커밋으로 따로 둔다 (역할은 새 경로 기준, `/micro-commit` 1단계).
- 기능 코드도 잘게 나눈다: Client Interface + Fake → Feature Model + 테스트 → View·Example → Impl + 테스트 → App 연결.

## 6. Claude Code 작업 방식
- 작업 시작 전 DEVELOPMENT_PLAN 의 해당 주차 목표와 이 문서들을 확인한다.
- 구조를 바꾸는 결정(새 외부 의존성, 모듈 종류 추가, 네트워크, 아키텍처 규칙 변경)은 먼저 제안하고 합의한 뒤 진행한다. 합의되면 이 문서와 ARCHITECTURE.md 를 같은 PR 에서 갱신한다.
- 작업 시작 전에 작업 범위를 정한다: In(이번에 다루는 흐름), Out(다루지 않는 것), 위협 모델(막는 대상이 실수인지 의도적 우회인지 같은 것. 있으면 한 줄), 수용 확인(끝났다고 판정할 실행 가능한 명령·절차). 팀 구현이면 설계자가 설계에 넣고, 혼자 하면 구현 전 계획에 적는다. 수용 확인은 구현한 쪽(팀이면 구현자)이 `/verify` 전에 실행하고 결과를 보고에 적는다 (수정 라운드마다 다시. 팀이면 테스트로 하는 확인은 구현자가 테스트를 쓰기만 하고, 실행은 리더의 `/verify` 가 대신한다). 그중 §3 표가 테스트를 요구하는 앱 동작은 그 단위 테스트로, git 훅 동작(`.githooks`)은 `make test-hooks` 로 레포에 커밋해 `make test`·CI(필수 체크 `ci-result`)가 다시 돌리게 한다. 그 밖의 확인(문구 검색, `.claude/hooks` 직접 실행, 테스트를 일부러 망가뜨려 보는 확인 등)은 커밋하지 않아도 된다. 구조 결정을 제안할 때는 함께 보이고, 그 밖에는 완료 보고에 보인다 (사용자가 바꾸면 그것을 쓴다). 리더는 `/arch-review` 인자로, `/pr` 은 PR 본문 "범위" 절로 리뷰어에게 넘긴다. 문서 몇 줄 같은 작은 변경은 생략할 수 있다 (없으면 Out 이 없다, §5 "리뷰 기준").
- 구현을 시작하기 전에 바꿀 동작을 설명하는 문서를 먼저 찾는다. §5 "리뷰 기준"의 문서 범위를 식별자(타입·함수·스킬 이름)와 동작을 설명하는 문구(예: "PR 전에", "커밋마다")로 검색해 영향 문서 목록을 만들고, 코드와 같은 작업에서 고친다. 구현 중에는 `.claude/hooks/doc-refs.sh`(PostToolUse) 가 고친 파일의 경로·이름을 언급하는 문서 줄을 알려 준다.
- 문서의 규칙 한 줄을 고칠 때는 그 줄이 속한 `##` 절 전체를 읽고, 같은 주제를 다른 말로 설명하는 줄(표의 열 이름 포함)도 함께 맞춘다. 검색은 표현이 다르면 놓치기 때문이다. 파일 전체가 아니라 절 하나만 읽는다.
- 이 문서와 ARCHITECTURE 의 규칙(허용·금지, 정의, 심각도, 처리)은 스킬·CI 리뷰 프롬프트·완료 기준에 다시 적지 않고 절을 가리킨다. 그곳에는 절차만 적는다. CLAUDE.md("작업 흐름"·"반드시 지킬 것")와 DEVELOPMENT_PLAN "작업 진행 방식"은 요약이고 상세는 이 문서를 가리킨다. 규칙 줄을 고치면 그 규칙의 핵심 문구(예: "순수 로직")로 §5 "리뷰 기준"의 문서 범위를 검색해 다시 적은 줄을 맞추거나 참조로 바꾼다 (그 줄이 `.github/workflows/claude-review.yml` 에 있으면 CI 리뷰 갈음 PR, §5).
- 문서에 쓰는 사실 주장(CI 동작, 스크립트 동작 등)은 근거 파일을 열어 확인한 뒤 쓴다. 외부 시스템이 돌려주는 값(GitHub 체크 상태값·API 응답 필드, CLI 출력 형식, Apple API 반환값·에러)에 기대는 규칙·코드는 문서만 보고 쓰지 않고 실제로 실행해 본 값으로 쓴다. 실행할 수 없으면(실기기 전용 API 등) 확인하지 못한 값이라고 보고에 적는다.
- 로컬 빌드·테스트는 자유롭게 실행한다 (`make test`).
- 역할 하나를 마칠 때마다 `/verify` → `/arch-review` 로 검증하고 멈춘다 (팀 구현이면 아래 "팀 구현" 흐름 끝까지 하고 멈춘다). **커밋(`/micro-commit`)과 PR(`/pr`)은 사용자가 지시할 때만** 실행한다.
- 처리를 정하지 않은 🔴 필수 지적을 남긴 채 커밋하거나 PR 을 만들지 않는다 (처리: §5 "리뷰 지적 처리").
- lint 오류를 `// swiftlint:disable` 로 숨기지 않는다.
- 사용자가 요청하지 않은 리팩터링이나 범위 확장은 하지 않는다. 발견한 문제는 보고한다.

### 팀 구현
리뷰 지적을 고친 곳에서 다시 지적이 나오는 반복을 막으려고, 설계와 검토를 구현 전에 하고 수정할 때도 같은 설계 기록을 이어받는다. 새 상태나 실패 경로가 생기는 구현(비동기 상태, 화면 상태, 저장 형식, 하네스 흐름)은 팀으로 한다. 문서 몇 줄·설정 같은 작은 변경은 위 흐름대로 혼자 한다. 리뷰 지적 수정도 고치는 방식이 새 상태나 실패 경로를 만들지 않으면(문서 불일치, 이름, 한 지점의 조건·값 수정) 팀 없이 리더가 직접 고친다. 이때도 리더가 같은 종류(같은 패턴의 다른 지점)를 §5 "리뷰 기준"의 범위 안에서 찾아 함께 고친다. 어느 쪽인지 애매하면 사용자에게 묻는다.

"팀 역할"은 아래 표의 역할이다 (§5 마이크로 커밋의 커밋 역할과 다르다). 리더 밖의 팀 역할은 리더가 띄운 Agent Teams 팀원이다 (사용자 설정 `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`. 꺼져 있으면 Agent 도구 서브에이전트로 대신한다). `/verify`·`/arch-review` 는 리더가 실행한다.

팀원의 컨텍스트는 호출마다 통째로 다시 읽히므로 오래 살릴수록 비싸진다. 그래서 맥락은 팀원이 아니라 파일로 잇는다:
- 팀원은 맡은 단계(설계·비판 통과까지, 구현, 대조)를 마치면 종료한다. 단계 안에서는 SendMessage 로 서로 묻고 답한다 (설계자↔비판자, 구현자끼리).
- 설계자는 설계를 레포의 `.claude/team/design.md`(gitignore, 워크트리마다 따로) 에 쓰고, 수정 라운드의 설계(같은 종류 찾기·수정 방식)는 그 파일에 덧붙인다. 리더는 지난 지적 목록을 같은 곳의 `findings.md` 에 쓴다. 다음 단계·라운드의 팀원은 새로 띄우고 이 파일 경로를 넘긴다. `/resume` 하면 그대로 이어받는다. 새 세션에서는 두 파일을 기록으로만 이어받고, `findings.md` 의 지적은 §5 "같은 지적"대로 다시 정한 뒤 넘긴다. 리더는 새 작업을 시작할 때 지난 작업의 두 파일과 구현자 빌드 로그(`build-*.log`, 아래 구현자 행)를 지운다.
- 모델: 판단이 드는 일은 `opus` 로 한다. 팀 역할(설계자·비판자·구현자·대조자)과 `/arch-review` 가 그렇다. 정해진 명령을 돌리고 그 결과의 기계적 실패(lint 등)를 고치거나 정해진 규칙대로 나누는 단순 작업만 `sonnet` 으로 한다(`/verify`·`/micro-commit`. `/verify` 가 고친 것은 뒤의 `/arch-review` 가 전체 변경분에서 본다). Agent Teams 팀원은 띄우는 프롬프트에 모델을 적고(예: "Use Opus for this teammate", 띄운 뒤에는 바꿀 수 없다), 서브에이전트는 Agent 도구 `model` 로, 스킬은 frontmatter `model` 로 정한다.
- 팀원 보고(SendMessage)는 결과·바꾼 파일·남은 쟁점만 적는다. 빌드 로그·diff 원문은 넣지 않는다 (리더 컨텍스트도 매 호출 다시 읽힌다).

| 팀 역할 | 하는 일 |
|---|---|
| 리더 (메인 대화) | 작업을 나눠 맡기고, `/verify`·`/arch-review` 를 실행하고, 사용자 결정을 묻고, 결과를 보고한다. 팀 없이 하는 리뷰 지적 수정(위) 밖에서는 직접 구현하지 않는다 |
| 설계자 | 구현 전에 설계를 낸다: 작업 범위(In/Out·위협 모델·수용 확인, 위 항목), 상태와 전이, await 지점별 취소·재진입·겹침·실패 경로와 그때 사용자에게 보이는 것, 설계가 기대는 외부 시스템 값(위 사실 주장 항목대로 실행해 본 값), 영향 문서 목록(위 항목) |
| 비판자 | 설계와 수정 방식을 §5 "리뷰 기준"(작업 범위 포함)으로 검토한다. 🔴 가 없고 수용 확인이 실행할 수 있으면 통과이고(🟡 는 보고에 적는다), 통과해야 구현을 시작한다. 두 번 오가도 통과하지 못하면 리더가 쟁점을 사용자에게 묻는다 |
| 구현자 | 통과한 설계대로 코드와 테스트를 쓰고, 설계자의 영향 문서 목록에 있는 문서를 같은 작업에서 고친다. 여럿이면 파일이 겹치지 않게 나눈다 (예: Client Impl / Feature). 확인은 수용 확인(위 항목. 테스트로 하는 확인은 테스트를 쓰기만 하고 실행은 리더의 `/verify` 가 대신한다)과 `make build` 만 하고, 종료 코드와 실패 줄만 보고한다 (예: `make build > .claude/team/build-<구현자 이름>.log 2>&1; echo "exit $?"; grep -m 20 -e '❌' -e 'error:' .claude/team/build-<구현자 이름>.log`. 실패 줄이 비어도 종료 코드가 0 이 아니면 실패다. 구현자가 여럿이면 같은 DerivedData 를 쓰므로 `make build` 는 리더가 정한 순서로 한 명씩 돌린다). `make lint`·전체 `make test` 는 돌리지 않는다 (포맷은 편집 훅이, lint·전체 테스트는 리더의 `/verify` 가 한다) |
| 대조자 | 수정 라운드에서 리더가 넘긴 `/arch-review` 결과와 전체 변경분을 지난 지적 목록(리더가 넘기는, 이 대화에서 고치기로 정한 지적. 보류·기각·범위 밖으로 정한 지적은 대조하지 않는다)과 대조해, 지난 지적이 같은 종류 전체로 고쳐졌는지 본다. 미흡은 같은 종류 중 §5 "리뷰 기준"으로 지금도 지적 대상(범위 밖이 아님)인 지점이 남은 경우다 |

비판자와 대조자의 판정은 처리를 정해 기록할 리뷰 지적(§5)이 아니라 다음 단계로 갈지(구현 시작, 다음 수정 라운드) 정하는 근거다. 대조자가 미흡하다고 판정하거나 `/arch-review` 에 새 지적이 나오면 리더는 멈추고 보고한다. 다음 수정 라운드는 사용자가 지시하거나(대조자 판정) 새 지적의 처리를 정한(§5) 뒤 시작한다.

흐름: 설계 → 비판 통과 → 구현 → `/verify` → `/arch-review` (대조자 대조는 지난 지적이 있는 수정 라운드에서만 한다). `/verify` 가 스스로 고친 것은 뒤의 `/arch-review` 가 전체 변경분에서 함께 보고, `/verify` 가 고치지 못한 실패는 구현자를 새로 띄워 `.claude/team/design.md` 경로와 실패 요약을 넘겨 고치되, 고치는 방식이 새 상태나 실패 경로를 만들면 설계자·비판자를 거친다. 리뷰 지적(로컬·CI)을 고칠 때도 같은 팀 역할(새로 띄운 팀원, 위 파일로 맥락을 잇는다)로 이 순서를 다시 돈다. 팀 없이 고치는 지적(위)은 리더가 같은 종류까지 고친 뒤 `/verify` → `/arch-review` 만 돈다. 팀으로 고칠 때:
1. 설계자가 지적과 같은 종류(같은 패턴의 다른 지점)를 §5 "리뷰 기준"의 범위 안에서 모두 찾는다. 범위 밖에서 찾은 지점은 고치지 않고 `범위 밖` 으로 보고한다 (처리는 §5 "리뷰 지적 처리").
2. 비판자가 수정 방식이 새 상태나 실패 경로를 만드는지 본다.
3. 구현자가 같은 종류를 한 번에 고친다.
4. `/verify` 뒤 `/arch-review` 로 고친 부분만이 아니라 전체 변경분을 다시 리뷰하고, 대조자가 지난 지적과 대조한다.

지적의 처리(반영·보류·기각·범위 밖)는 팀이 아니라 §5 "리뷰 지적 처리"대로 사용자가 정한다.
