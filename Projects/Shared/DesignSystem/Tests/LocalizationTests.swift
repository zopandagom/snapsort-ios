import Foundation
import Testing
@testable import DesignSystem

struct LocalizationTests {
  private func localizedBundle(_ language: String) throws -> Bundle {
    let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"), "\(language).lproj 없음")
    return try #require(Bundle(path: path))
  }

  @Test("리소스 번들에 ko·en 두 언어가 다 있다(카탈로그의 ko 값이 빠지면 한국어 기기가 영어를 본다)")
  func bundleHasKoreanAndEnglish() throws {
    _ = try self.localizedBundle("ko")
    _ = try self.localizedBundle("en")
  }

  @Test("언어별 문구와 처리방침 주소: 영어는 영어판 페이지를 연다")
  func perLanguageValues() throws {
    let koBundle = try self.localizedBundle("ko")
    let enBundle = try self.localizedBundle("en")
    let key = "https://zopandagom.github.io/snapsort-ios/privacy/"
    #expect(koBundle.localizedString(forKey: "다시 시도", value: nil, table: nil) == "다시 시도")
    #expect(enBundle.localizedString(forKey: "다시 시도", value: nil, table: nil) == "Try Again")
    #expect(koBundle.localizedString(forKey: key, value: nil, table: nil) == key)
    #expect(enBundle
      .localizedString(forKey: key, value: nil, table: nil) ==
      "https://zopandagom.github.io/snapsort-ios/privacy/en/")
  }

  @Test("테스트 언어(ko)에서는 한국어 문구와 한국어 처리방침 주소")
  func languageIsKorean() {
    #expect(String(localized: "다시 시도", bundle: .module) == "다시 시도")
    #expect(PrivacyPolicyLink.url?.absoluteString == "https://zopandagom.github.io/snapsort-ios/privacy/")
  }
}
