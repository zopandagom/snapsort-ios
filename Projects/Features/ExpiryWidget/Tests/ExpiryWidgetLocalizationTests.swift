import Foundation
import Testing
@testable import ExpiryWidgetFeature

/// 카탈로그의 모든 키에 ko·en 값이 있어야 리소스 번들에 두 lproj 가 생긴다(ko 가 빠지면 한국어 기기도 영어가 된다).
/// 위젯 Extension 에 이 번들이 빠지면 `Bundle.module` 에서 죽으므로 담기는지는 빌드 산출물로 따로 본다.
struct ExpiryWidgetLocalizationTests {
  @Test("모듈 번들에 ko·en lproj 가 모두 있다", arguments: ["ko", "en"])
  func bundleHasLanguage(language: String) {
    #expect(Bundle.module.path(forResource: language, ofType: "lproj") != nil)
  }

  @Test("lproj 마다 그 언어 문구를 돌려준다")
  func lprojReturnsLanguageValue() throws {
    let english = try #require(Bundle.module.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
    let korean = try #require(Bundle.module.path(forResource: "ko", ofType: "lproj").flatMap(Bundle.init(path:)))

    #expect(english.localizedString(forKey: "만료 임박", value: nil, table: nil) == "Expiring Soon")
    #expect(korean.localizedString(forKey: "만료 임박", value: nil, table: nil) == "만료 임박")
  }
}
