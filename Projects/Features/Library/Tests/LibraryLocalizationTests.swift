import Core
import Foundation
import NotificationTesting
import PhotoStoreTesting
import Testing
@testable import LibraryFeature

/// 현지화: 모듈 번들의 언어 폴더와 만료 알림의 문구 언어. 테스트는 워크스페이스 스킴의 테스트 언어 ko 로 돈다.
@MainActor
struct LibraryLocalizationTests {
  @Test("LibraryFeature 번들에 ko·en 언어 폴더가 둘 다 있다(ko 값이 빠지면 한국어 기기에서도 영어가 된다)")
  func bundleHasKoreanAndEnglish() {
    #expect(Bundle.module.path(forResource: "ko", ofType: "lproj") != nil)
    #expect(Bundle.module.path(forResource: "en", ofType: "lproj") != nil)
  }

  @Test("en 언어 폴더는 카탈로그의 영어 값과 복수형을 돌려준다")
  func englishTable() throws {
    let path = try #require(Bundle.module.path(forResource: "en", ofType: "lproj"))
    let english = try #require(Bundle(path: path))

    #expect(english.localizedString(forKey: "기프티콘", value: nil, table: nil) == "Coupons")
    let photos = english.localizedString(forKey: "사진 %lld장", value: nil, table: nil)
    // 복수 규칙은 형식화 로캘을 따른다(테스트 언어 ko 는 늘 other 라 en 로캘을 준다).
    let locale = Locale(identifier: "en_US")
    #expect(String(format: photos, locale: locale, 1) == "1 photo")
    #expect(String(format: photos, locale: locale, 3) == "3 photos")
  }

  @Test("테스트 언어 ko 에서는 문구 언어가 ko 이고 문구는 한국어다")
  func languageIsKorean() {
    #expect(LibraryText.language == "ko")
    #expect(ImageCategory.gifticon.title == "기프티콘")
  }

  @Test("다른 언어로 예약된 만료 알림은 지우고 지금 언어로 다시 예약한다(언어 변경), 옛 v1 알림도 바꾼다")
  func languageChangeReschedules() async {
    let english = ["expiry.v2.en.gregorian.20261022.0.1", "expiry.v2.en.gregorian.20261028.1.0"]
    let legacy = ["expiry.v1.gregorian.20261022.0.1"]
    let photoStore = PhotoStoreClientFake(images: [.extractedGifticon(id: "a", expiryDate: .date(2026, 10, 29))])
    let notification = NotificationClientFake(
      authorization: .authorized,
      pending: (english + legacy).map { ReminderFixture.request(id: $0) }
    )
    let model = ReminderFixture.model(photoStore: photoStore, notification: notification)
    let appear = Task { await model.onAppear() }

    await waitUntil { notification.pendingRequests.map(\.id) == ReminderFixture.expectedIDsFor1029 }
    #expect(notification.removedBatches == [Set(english + legacy)])

    appear.cancel()
    await appear.value
  }
}
