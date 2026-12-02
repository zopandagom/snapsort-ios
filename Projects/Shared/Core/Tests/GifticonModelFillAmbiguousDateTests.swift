import Core
import CoreGraphics
import Foundation
import Testing

/// 모호해 날짜로 읽지 않은 빗금 두 자리 연도("31/12/26")와 모델 보강 확인. OCR 줄은 지어낸 텍스트다.
/// 규칙은 이 날짜를 비우므로(`DateMention`), 모델 답 확인도 이 날짜를 "읽지 못한 날짜"로 보고 더 이른 답을 받지 않는다.
struct GifticonModelFillAmbiguousDateTests {
  @Test(
    "원문에 모호해 날짜로 읽지 않은 숫자 세 묶음 날짜가 있으면 받지 않는다",
    arguments: ["26/12/31 연장", "31/12/26", "This voucher expires on 31/12/26."]
  )
  func rejectsWhenAmbiguousNumericDateExists(_ text: String) {
    let lines = [line("아메리카노 T", y: 0.3), line("유효 2026.06.30", y: 0.5), line(text, y: 0.7)]
    #expect(fillExpiry("2026.06.30", lines) == nil)
  }

  @Test("모호해 날짜로 읽지 않은 날짜에 붙은 \"까지\" 도 규칙의 만료일 단서다")
  func treatsAmbiguousDeadlineAsRuleClue() {
    let placeFound = GifticonInfo(expiryDate: nil, redemptionPlace: "키프시 카페")
    #expect(!GifticonExtractor.needsModelFill(placeFound, textLines: [line("31/12/26까지 사용")]))
    #expect(GifticonExtractor.needsModelFill(placeFound, textLines: [line("아메리카노 T"), line("1234-5678-9012")]))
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

private func fillExpiry(_ answer: String, _ lines: [RecognizedTextLine]) -> LocalDate? {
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
