import Core
import Foundation
import ImageAnalysisTesting
import LibraryFeature
import MapTesting
import NotificationTesting
import PasteboardTesting
import PhotoLibraryTesting
import PhotoStoreInterface
import PhotoStoreTesting
import SwiftUI

/// Example 앱 시나리오. 실행 인자 `-scenario <rawValue>` 로 고른다(예: `xcrun simctl launch <기기> <번들> -scenario gifticonEmpty`).
enum ExampleScenario: String {
  /// 기본. 모든 기프티콘 데모 상태와 주소·번호 캡처가 있다.
  case standard
  /// 기프티콘이 없다. 보관함에 기프티콘 카드가 없어 빈 목록은 Preview "기프티콘 - 빈 목록"에서 본다.
  case gifticonEmpty
  /// 기프티콘 목록 처음 읽기만 실패한다. 다시 시도하면 목록이 보인다. 목록만 따로 만든 저장소 대역을 써서 보관함 홈 곧 만료 띠는 그대로 보인다.
  /// 한계: 목록과 홈·상세가 다른 대역이라 목록 줄 버튼으로 바꾼 사용 여부가 홈 띠·상세에 반영되지 않고, 상세 버튼으로 바꾼 값도 목록에 반영되지 않는다.
  case gifticonFailing
  /// 알림을 거부했다. 보관함에 "설정에서 알림 켜기"가 보인다.
  case notificationDenied
  /// 지도 앱을 열지 못한다. 주소를 누르면 실패 안내가 뜬다.
  case mapsUnavailable
  /// 여행이 없다. 보관함에 여행 카드가 없어 빈 여행 목록은 Preview "여행 - 빈 목록"에서 본다.
  case tripEmpty
  /// 장소 이름 요청이 모두 실패한다. 캐시가 없는 여행(도쿄·태평양) 상세는 1.5초 뒤 기간을 제목으로 쓴다.
  case tripGeocodingFailing
  /// 여행 목록 처음 읽기만 실패한다. 다시 시도하면 목록이 보인다.
  case tripStoreFailing
  /// 제한 접근이다. 보관함 배너와 여행 목록 안내가 보인다.
  case limited
  /// 영수증 목록 처음 읽기만 실패한다. 다시 시도하면 목록이 보인다.
  case receiptFailing
  /// 영수증이 모두 확인 중이다(데모 짝수 번은 OCR 대기, 홀수 번과 여행 영수증은 추출 대기).
  case receiptChecking
  /// 쇼핑·대화·지도 카테고리 처음 읽기만 실패한다. 다시 시도하면 격자가 보인다.
  case captureGroupFailing
  /// 검색 목록 처음 읽기만 실패한다. 검색 필드를 누르면 실패 화면이 뜨고, 다시 시도하면 결과가 보인다.
  case searchFailing
  /// 검색 목록 읽기가 1.5초 걸린다. 열자마자 입력하거나 읽는 중에 "글자 사진 추가"를 눌러 겹침을 본다.
  case searchSlow
  /// 정리 도우미: 보관함 "정리 도우미" 카드에서 만료됨·사용함 후보(추정 만료일은 기본 해제)와 최근 스크린샷 화면을 본다.
  /// 삭제하면 보관함 대역이 증분 변경을 보내 저장소 반영과 진행률이 이어진다. CU 한 장은 보관함에 없어 "건너뜀" 안내가 뜬다.
  case cleanup
  /// 정리 삭제의 첫 요청이 실패한다(알림 창, 선택 유지). 다시 누르면 성공한다.
  case cleanupDeleteFailing
  /// 정리 삭제의 첫 요청을 확인 창에서 취소한 것처럼 돌려준다(변화 없음). 다시 누르면 성공한다.
  case cleanupDeleteCancelled
  /// 정리 삭제가 2초 걸린다(확인 창이 떠 있는 동안). 그동안 다시 누르기·뒤로 갔다 오기를 본다.
  case cleanupDeleteSlow
  /// 앱 루트가 빈 영수증 목록이다. 보관함은 영수증이 없으면 카드를 숨겨 빈 목록에 갈 수 없어 루트를 바꾼다.
  case receiptEmpty
  /// 보관함 카드의 대표 썸네일이 모두 iCloud 에만 있다. 모든 칸이 카테고리 색 면 + 아이콘이다.
  case homeInCloudOnly
  /// 썸네일 읽기가 1.5초 걸린다. 카드 칸이 중립 면(진행 표시 없음)에서 사진으로 바뀐다.
  case homeSlowThumbnails
  /// 보관함과 저장소 비교 중이라 첫 진행률이 오지 않는다. 인덱싱 카드가 "준비 중"(로딩 점)이다.
  case indexingPreparing
  /// 사진 분류는 끝나고 글자를 읽는 중이다. 인덱싱 카드가 2단계(문서 스캔 그림·라일락 막대)다.
  case indexingRecognizingText
  /// 분류 중 카드의 "홈으로 나가도 계속"을 누르면 지금은 시작할 수 없어 "지금은 시작할 수 없습니다" 안내가 보인다(기본은 눌러 시작해 버튼 대신 "홈으로 나가도 이어서 분류합니다" 안내 줄이 보인다).
  case continuedTryLater
  /// 분류 중 카드의 "홈으로 나가도 계속"을 누르면 이 기기에서 쓸 수 없어 버튼이 사라지고 안내가 보인다.
  case continuedUnavailable
  /// 계속 처리 분류가 이미 돌고 있어(첫 분류 자동 요청처럼) 분류 중 카드에 버튼 대신 "홈으로 나가도 이어서 분류합니다" 안내 줄이 보인다.
  case continuedActive
  /// 화면 진입 3초 뒤 Example 이 다 한 진행률(128/126/2)을 보낸다. 분류 완료 카드가 뜨고 반짝이·햅틱이 한 번 나고,
  /// 약 2.5초 뒤 접히면 "읽지 못한 2장" 카드가 남는다. 기본 시나리오에서는 아래 "분류 마치기" 단추로 같은 것을 본다.
  case celebrationAuto
  /// 앱이 뒤로 가면(홈으로 나감) Example 이 다 한 진행률을 보낸다. 다시 앞으로 오면 그때 분류 완료 카드가 뜬다.
  case celebrationInBackground
  /// 기프티콘 목록 줄 버튼·줄 밀기로 사용함으로 바꾸는 쓰기가 늘 실패한다. 알림이 뜨고 줄은 그대로다.
  case gifticonUsageFailing
  /// 기프티콘 목록 줄 버튼·줄 밀기의 쓰기가 1.5초 걸린다. 쓰는 동안 그 줄의 버튼은 막히고 밀기 단추가 없으며, 다른 줄은 함께 바꿀 수 있다.
  case gifticonUsageSlow
  /// 스토어 스크린샷 데이터(`StoreScreenshotData`, 지어낸 교환처·번호와 코드로 그린 그림)로 `-storeScreen <화면>` 하나를 띄운다
  /// (`StoreScreenshotRoot`). 디버그 줄·데모 버튼이 없고, "지금"은 2026-11-03 09:41 고정이다(데이터 언어 ko 는 서울, en 은 로스앤젤레스 시간대).
  /// 데이터 언어는 Example 이 고른 언어를 따른다(`-AppleLanguages`). `scripts/store-screenshots.sh` 가 쓴다.
  case storeScreenshots

  static var current: ExampleScenario {
    UserDefaults.standard.string(forKey: "scenario").flatMap(ExampleScenario.init(rawValue:)) ?? .standard
  }
}

/// Fake 가 받은 마지막 주소·복사 값과 장소 이름 요청 수, 정리 도우미의 읽은 횟수와 삭제 요청 수를 보인다(Example 전용 디버그 줄).
/// Fake 는 관찰할 수 없어 0.5초마다 다시 읽는다.
/// 정리 화면에서 한 번 지우면 `gifticons()` 읽은 횟수가 1 늘어야 한다(변경 한 번 = 다시 읽기 한 번).
struct FakeRecordView: View {
  let map: MapClientFake
  let pasteboard: PasteboardClientFake
  var photoStore: PhotoStoreClientFake?
  var photoLibrary: PhotoLibraryClientFake?

  var body: some View {
    TimelineView(.periodic(from: .now, by: 0.5)) { _ in
      VStack(alignment: .leading, spacing: 2) {
        Text("지도로 넘긴 주소: \(self.map.openedAddresses.last ?? "없음")")
        Text("복사한 값: \(self.pasteboard.copiedTexts.last ?? "없음")")
        Text("장소 이름 요청 \(self.map.placeNameRequests.count)번")
        if let photoStore = self.photoStore, let photoLibrary = self.photoLibrary {
          let reads = "gifticons() \(photoStore.gifticonsCallCount)번 · 최근 스크린샷 읽기 \(photoStore.captureInboxCallCount)번"
          Text("\(reads) · 삭제 요청 \(photoLibrary.deletionRequests.count)번")
        }
      }
      .padding(8)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(.thinMaterial, in: .rect(cornerRadius: 8))
    }
  }
}

@MainActor
func captureActionsPreviewModel(
  photoStore: PhotoStoreClientFake?,
  imageAnalysis: ImageAnalysisClientFake = .previewGifticons()
) -> CaptureActionsModel {
  CaptureActionsModel(
    photoStore: photoStore,
    imageAnalysis: imageAnalysis,
    map: MapClientFake(),
    pasteboard: PasteboardClientFake()
  )
}

extension PreviewGifticons {
  /// 기프티콘 목록에서 연 것처럼 상세에 넘길 데모 항목.
  static func item(_ index: Int) -> GifticonListItem? {
    let now = Date()
    guard let image = PreviewGifticons.images(today: LocalDate(now, calendar: .current), now: now)
      .first(where: { $0.id == PreviewPhotos.id(.gifticon, index) })
    else { return nil }
    return GifticonListItem(
      asset: image.asset,
      status: image.gifticon.map { .extracted($0) } ?? .checking,
      isUsed: self.usedIDs.contains(image.id),
      valuesMayBeFromModel: image.gifticonModelFill == .stale || image.gifticonModelFill == .sourcesUnknown
    )
  }
}

@MainActor
private func gifticonListPreview(photoStore: PhotoStoreClientFake) -> some View {
  NavigationStack {
    GifticonListView(
      model: GifticonListModel(photoStore: photoStore),
      categoryModel: CategoryModel(photoLibrary: PhotoLibraryClientFake.previewAuthorized, photoStore: photoStore)
    )
  }
}

/// 기프티콘 목록에서 연 상세(`gifticonIndex`) 또는 그 밖의 상세(nil, 문서 첫 장의 주소·번호 캡처).
@MainActor
private func detailPreview(gifticonIndex: Int?) -> some View {
  let photoStore = PhotoStoreClientFake.previewClassified()
  let item = gifticonIndex.flatMap { PreviewGifticons.item($0) }
  return NavigationStack {
    PhotoDetailView(
      model: CategoryModel(photoLibrary: PhotoLibraryClientFake.previewAuthorized, photoStore: photoStore),
      captureModel: captureActionsPreviewModel(photoStore: photoStore),
      asset: item?.asset ?? .stub(id: PreviewPhotos.id(.document, 0)),
      gifticon: item
    )
  }
}

#Preview("기프티콘 - 목록") {
  gifticonListPreview(photoStore: PhotoStoreClientFake.previewClassified())
}

#Preview("기프티콘 - 빈 목록") {
  gifticonListPreview(photoStore: PhotoStoreClientFake.previewClassified(includesGifticons: false))
}

#Preview("기프티콘 - 실패") {
  // 처음 읽기만 실패해, 다시 시도하면 목록이 보인다.
  gifticonListPreview(photoStore: PhotoStoreClientFake.previewClassified(gifticonsErrors: [0: .failed]))
}

#Preview("기프티콘 - 상세(바코드)") {
  detailPreview(gifticonIndex: 0)
}

#Preview("기프티콘 - 상세(바코드 없음)") {
  detailPreview(gifticonIndex: 3)
}

#Preview("기프티콘 - 상세(인식 실패)") {
  detailPreview(gifticonIndex: 4)
}

#Preview("상세 - 주소·번호") {
  detailPreview(gifticonIndex: nil)
}

#Preview("기프티콘 - 상세 넘기기(섹션)") {
  // 기프티콘 목록 한 섹션에서 연 것처럼 모든 데모 줄을 장으로 싣는다. 넘기면 장마다 기프티콘 정보·바코드가 바뀌고,
  // 3번은 작은 대체 버전 안내, 7번은 iCloud 에만 있는 장이다.
  let photoStore = PhotoStoreClientFake.previewClassified()
  let pages = PreviewGifticons.demos.indices.compactMap { PreviewGifticons.item($0) }
    .map { PhotoPage(asset: $0.asset, gifticon: $0) }
  NavigationStack {
    PhotoDetailView(
      model: CategoryModel(photoLibrary: PhotoLibraryClientFake.previewAuthorized, photoStore: photoStore),
      captureModel: captureActionsPreviewModel(photoStore: photoStore),
      pages: pages,
      index: 2
    )
  }
}
