import Foundation

/// Library 문구의 언어. 문구는 이 모듈의 `Localizable.xcstrings` 에서 `bundle: .module` 로 찾으므로,
/// 시스템이 이 번들에서 고른 언어(`ko`·`en`, 지원하지 않는 언어면 개발 지역 `en`)가 화면·알림 문구의 언어다.
enum LibraryText {
  /// 만료 알림 식별자에 넣어, 언어를 바꾸면 다음 동기화가 옛 언어 알림을 새 언어로 바꾸게 한다(`ExpiryReminder.notificationRequest`).
  static var language: String {
    Bundle.module.preferredLocalizations.first ?? "en"
  }
}
