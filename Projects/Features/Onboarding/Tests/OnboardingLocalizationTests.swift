import Foundation
import Testing
@testable import OnboardingFeature

/// 카탈로그의 모든 키에 ko·en 값이 있어야 리소스 번들에 두 lproj 가 생긴다(ko 가 빠지면 한국어 기기도 영어가 된다).
struct OnboardingLocalizationTests {
  @Test("모듈 번들에 ko·en lproj 가 모두 있다", arguments: ["ko", "en"])
  func bundleHasLanguage(language: String) {
    #expect(Bundle.module.path(forResource: language, ofType: "lproj") != nil)
  }

  @Test("lproj 마다 그 언어 문구를 돌려준다")
  func lprojReturnsLanguageValue() throws {
    let english = try #require(Bundle.module.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
    let korean = try #require(Bundle.module.path(forResource: "ko", ofType: "lproj").flatMap(Bundle.init(path:)))

    #expect(english.localizedString(forKey: "정리 시작하기", value: nil, table: nil) == "Get Started")
    #expect(korean.localizedString(forKey: "정리 시작하기", value: nil, table: nil) == "정리 시작하기")
  }
}
