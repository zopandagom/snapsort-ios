import Core
import CoreGraphics
import Foundation
import Testing

/// 모호해 날짜로 읽지 않은 두 자리 연도(한글 없는 쿠폰의 "31/12/26"·"31.12.26")와 모델 보강 확인. OCR 줄은 지어낸 텍스트다.
/// 규칙은 이 날짜를 비우므로(`DateMention`), 모델 답 확인도 이 날짜를 "읽지 못한 날짜"로 보고 더 이른 답을 받지 않는다.
struct GifticonModelFillAmbiguousDateTests {
  @Test(
    "한글 없는 원문에 모호해 날짜로 읽지 않은 두 자리 연도가 있으면 지역과 상관없이 받지 않는다",
    arguments: [
      "26/12/31 extension", "31/12/26", "This voucher expires on 31/12/26.", "31.12.26", "31. 12. 26", "26-12-31",
    ]
  )
  func rejectsWhenAmbiguousNumericDateExists(_ text: String) {
    let lines = [line("Americano T", y: 0.3), line("Valid until 2026.06.30", y: 0.5), line(text, y: 0.7)]
    for locale in ["ko_KR", "en_US", "de_DE"] {
      #expect(fillExpiry("2026.06.30", lines, calendar: localeCalendar(locale)) == nil, "\(locale)")
    }
  }

  @Test("한글 원문은 13 이상으로 시작하는 두 자리 연도를 연·월·일로 읽어 다른 날짜처럼 비교한다")
  func comparesKoreanTwoDigitYearAsReadDate() {
    // "25.12.20" 은 일·월·연(2020-12-25)도 그럴듯해 한글이 없으면 읽지 않은 날짜가 되어 받지 않는다.
    let earlier = [line("아메리카노 T", y: 0.3), line("유효 2026.06.30", y: 0.5), line("발행 25.12.20", y: 0.7)]
    #expect(fillExpiry("2026.06.30", earlier, calendar: localeCalendar("en_GB")) == day(2026, 6, 30))
    let later = [line("아메리카노 T", y: 0.3), line("유효 2026.06.30", y: 0.5), line("31.12.26 연장", y: 0.7)]
    #expect(fillExpiry("2026.06.30", later, calendar: localeCalendar("en_GB")) == nil)
  }

  @Test(
    "날짜로 읽지 않은 숫자 세 묶음에 붙은 \"까지\" 도 규칙의 만료일 단서다",
    arguments: ["01/02/05까지 사용", "01. 02. 05까지 사용", "01.02.05까지 사용"]
  )
  func treatsUnreadDeadlineAsRuleClue(_ text: String) {
    // 두 해석(월·일·연, 일·월·연) 모두 연도가 2005년이라 날짜로 읽지 않는다. `unreadNumericDeadlinePattern` 경로다.
    let placeFound = GifticonInfo(expiryDate: nil, redemptionPlace: "키프시 카페")
    #expect(!GifticonExtractor.needsModelFill(placeFound, textLines: [line(text)]))
  }

  @Test("13 이상으로 시작하는 두 자리 연도에 붙은 \"까지\" 는 한글이라 날짜로 읽혀 단서다")
  func treatsKoreanTwoDigitYearDeadlineAsRuleClue() {
    let placeFound = GifticonInfo(expiryDate: nil, redemptionPlace: "키프시 카페")
    #expect(!GifticonExtractor.needsModelFill(placeFound, textLines: [line("31/12/26까지 사용")]))
    #expect(!GifticonExtractor.needsModelFill(placeFound, textLines: [line("31. 12. 26까지 사용")]))
    // 요일·시각이 끼면 읽지 않은 날짜의 "까지" 패턴에 걸리지 않아, 날짜로 읽혀야만 단서가 된다.
    #expect(!GifticonExtractor.needsModelFill(placeFound, textLines: [line("31/12/26 (목) 23:59까지 사용")]))
    #expect(GifticonExtractor.needsModelFill(placeFound, textLines: [line("아메리카노 T"), line("1234-5678-9012")]))
  }

  @Test("띄어 쓴 점 두 자리 연도를 읽으면 다른 날짜처럼 비교한다")
  func comparesSpacedDotDateAsReadDate() {
    let earlier = [line("유효 2026.06.30", y: 0.5), line("발행 25. 01. 02", y: 0.7)]
    #expect(fillExpiry("2026.06.30", earlier) == day(2026, 6, 30))
    let later = [line("유효 2026.06.30", y: 0.5), line("26. 12. 31 연장", y: 0.7)]
    #expect(fillExpiry("2026.06.30", later) == nil)
  }

  @Test("쿠폰 번호·전화번호는 읽지 않은 날짜로 세지 않는다")
  func acceptsWithCouponAndPhoneNumbers() {
    let lines = [line("유효 2026.06.30", y: 0.5), line("1234-5678-9012", y: 0.6), line("010-1234-5678", y: 0.7)]
    #expect(fillExpiry("2026.06.30", lines) == day(2026, 6, 30))
  }
}

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
  return calendar
}()

/// 테스트의 기본 기준일(이미지 생성 시각).
private let referenceDate = calendar.date(from: DateComponents(year: 2026, month: 10, day: 18, hour: 12))!

private func localeCalendar(_ identifier: String) -> Calendar {
  var localized = calendar
  localized.locale = Locale(identifier: identifier)
  return localized
}

private func fillExpiry(
  _ answer: String,
  _ lines: [RecognizedTextLine],
  calendar: Calendar = calendar
) -> LocalDate? {
  GifticonExtractor.filling(
    GifticonInfo(expiryDate: nil, redemptionPlace: nil),
    with: GifticonModelAnswer(expiryText: answer, redemptionPlace: nil),
    from: lines,
    referenceDate: referenceDate,
    calendar: calendar
  ).expiryDate
}

private func day(_ year: Int, _ month: Int, _ day: Int) -> LocalDate? {
  LocalDate(year: year, month: month, day: day)
}

private func line(_ text: String, y: CGFloat = 0.5) -> RecognizedTextLine {
  RecognizedTextLine(text: text, confidence: 1, boundingBox: CGRect(x: 0.1, y: y, width: 0.8, height: 0.03))
}
