import CoreGraphics
import Foundation
import Testing
@testable import Core

// 영어 기프티콘(영어 라벨·영문 날짜·숫자 날짜의 월·일 순서·영어 안내문). 도우미(`extract`·`line`)는 GifticonExtractorTests.swift 에 있다.
// 테스트의 OCR 줄은 지어낸 텍스트이고 브랜드는 가상 이름, 번호는 지어낸 값이다. 실제 기프티콘에서 읽은 텍스트는 넣지 않는다 (docs/CONVENTIONS.md §3).

extension GifticonExtractorTests {
  // MARK: - 만료일 라벨

  @Test(
    "영어 만료일 라벨 뒤 날짜를 만료일로 읽는다",
    arguments: [
      "Expires: Dec 31, 2026", "Expires on Dec 31, 2026", "Expiration Date: 12/31/2026", "Expiry date 31 Dec 2026",
      "Exp. Date 12/31/2026", "EXP 2026.12.31", "Valid until December 31st, 2026", "Valid thru 12/31/26",
      "Good through Dec 31 2026", "Use by: 2026-12-31", "Expiration: 12-31-2026",
    ]
  )
  func readsEnglishExpiryLabel(_ text: String) {
    let info = self.extract([line("Kipsy Coffee eGift", y: 0.2), line(text, y: 0.5), line("Issued 10/01/2026", y: 0.8)])
    #expect(info.expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test("영어 만료일 라벨 아래 줄의 날짜를 읽는다")
  func readsEnglishExpiryValueBelowLabel() {
    #expect(self.extract([line("Expiration Date", y: 0.5), line("Dec 31, 2026", y: 0.55)]).expiryDate
      == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test("영어 라벨 뒤 기간은 끝 날짜를 쓴다")
  func readsEndOfEnglishRange() {
    #expect(self.extract([line("Valid thru Jan 1, 2026 - Dec 31, 2026")]).expiryDate
      == LocalDate(year: 2026, month: 12, day: 31))
    #expect(self.extract([line("Valid thru Jan 1 to Dec 31, 2026")]).expiryDate == LocalDate(
      year: 2026,
      month: 12,
      day: 31
    ))
  }

  @Test("라벨 끝 뒤가 글자인 낱말은 영어 라벨이 아니다", arguments: ["Experience 12/31/2026", "Expired 12/31/2026", "Usebyte 12/31/2026"])
  func ignoresEnglishLabelInsideWord(_ text: String) {
    #expect(self.extract([line(text)]).expiryDate == nil)
  }

  @Test("한국어 라벨은 값이 붙어 읽혀도 라벨이다")
  func keepsKoreanLabelWithAttachedValue() {
    #expect(self.extract([line("사용처이마트")]).redemptionPlace == "이마트")
    #expect(self.extract([line("유효기간2026.12.31")]).expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test("영어 라벨 뒤 날짜 앞에 다른 글이 있으면 비운다")
  func ignoresTextBeforeDateAfterEnglishLabel() {
    #expect(self.extract([line("Expires after purchase 12/31/2026")]).expiryDate == nil)
  }

  @Test("영어 만료일 라벨 줄은 교환처 값 줄이 아니다")
  func skipsEnglishExpiryLabelAsPlaceValue() {
    let info = self.extract([line("Redeem at", y: 0.5), line("Expires 12/31/2026", y: 0.55)])
    #expect(info.redemptionPlace == nil)
    #expect(info.expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  // MARK: - 숫자 날짜의 월·일 순서

  @Test(
    "연도가 끝인 숫자 날짜는 월·일 중 하나로만 읽히면 지역과 상관없이 그것이다",
    arguments: ["en_US", "en_GB", "ko_KR"]
  )
  func readsUnambiguousYearLastDate(_ locale: String) {
    let calendar = Self.calendar(locale: locale)
    let lines = { (text: String) in [self.line("Expires \(text)")] }
    #expect(self.extract(lines("12/31/2026"), calendar: calendar).expiryDate == LocalDate(
      year: 2026,
      month: 12,
      day: 31
    ))
    #expect(self.extract(lines("31/12/2026"), calendar: calendar).expiryDate == LocalDate(
      year: 2026,
      month: 12,
      day: 31
    ))
    #expect(self.extract(lines("31.12.2026"), calendar: calendar).expiryDate == LocalDate(
      year: 2026,
      month: 12,
      day: 31
    ))
  }

  @Test(
    "월·일이 모두 될 수 있는 숫자 날짜는 지역의 날짜 순서로 읽는다",
    arguments: [
      ("en_US", LocalDate(year: 2027, month: 3, day: 4)),
      ("en_GB", LocalDate(year: 2027, month: 4, day: 3)),
      ("en_AU", LocalDate(year: 2027, month: 4, day: 3)),
      ("ko_KR", LocalDate(year: 2027, month: 3, day: 4)),
    ]
  )
  func readsAmbiguousYearLastDateByRegion(_ locale: String, expected: LocalDate?) {
    let calendar = Self.calendar(locale: locale)
    #expect(self.extract([self.line("Expires 03/04/2027")], calendar: calendar).expiryDate == expected)
  }

  @Test(
    "두 자리 연도 숫자 날짜는 12 이하 시작이면 지역 순서, 13 이상 시작이면 한글 쿠폰은 연·월·일이고 아니면 모호할 때 비운다",
    arguments: [
      // 12 이하로 시작: 구분 기호와 상관없이 2000~2012년(연·월·일)을 빼고 지역의 월·일 순서(한국 지역도 월이 앞).
      ("en_US", "Expires 01/02/27", LocalDate(year: 2027, month: 1, day: 2)),
      ("en_GB", "Expires 01/02/27", LocalDate(year: 2027, month: 2, day: 1)),
      ("ko_KR", "유효기간 01/02/27", LocalDate(year: 2027, month: 1, day: 2)),
      ("ko_KR", "유효기간 12/31/26", LocalDate(year: 2026, month: 12, day: 31)),
      ("en_US", "Expires 12-31-26", LocalDate(year: 2026, month: 12, day: 31)),
      ("en_US", "Expires 12-01-26", LocalDate(year: 2026, month: 12, day: 1)),
      ("en_GB", "Expires 12-01-26", LocalDate(year: 2026, month: 1, day: 12)),
      ("de_DE", "Expires 05.01.26", LocalDate(year: 2026, month: 1, day: 5)),
      ("ko_KR", "유효기간 12.01.26", LocalDate(year: 2026, month: 12, day: 1)),
      ("ko_KR", "유효기간 05.01.26", LocalDate(year: 2026, month: 5, day: 1)),
      // 월·일·연·일·월·연 모두 연도가 2000~2012년이면 날짜가 아니다.
      ("en_US", "Expires 01/02/05", nil),
      ("de_DE", "Expires 05.01.10", nil),
      // 13 이상으로 시작하고 한글이 있으면 구분 기호·지역과 상관없이 연·월·일(한국 5년 쿠폰 "31.12.26" 은 2031년이다).
      ("ko_KR", "유효기간 26/12/31", LocalDate(year: 2026, month: 12, day: 31)),
      ("en_US", "유효기간 26/12/31", LocalDate(year: 2026, month: 12, day: 31)),
      ("en_GB", "유효기간 26/12/31", LocalDate(year: 2026, month: 12, day: 31)),
      ("ko_KR", "유효기간 31/12/26", LocalDate(year: 2031, month: 12, day: 26)),
      ("ko_KR", "유효기간 26.12.31", LocalDate(year: 2026, month: 12, day: 31)),
      ("ko_KR", "유효기간 26-12-31", LocalDate(year: 2026, month: 12, day: 31)),
      ("ko_KR", "유효기간 31.12.26", LocalDate(year: 2031, month: 12, day: 26)),
      ("en_KR", "유효기간 26.12.31", LocalDate(year: 2026, month: 12, day: 31)),
      ("en_GB", "유효기간 26.12.31", LocalDate(year: 2026, month: 12, day: 31)),
      ("de_DE", "유효기간 31.12.26", LocalDate(year: 2031, month: 12, day: 26)),
      ("ko_KR", "유효기간 26/01/05", LocalDate(year: 2026, month: 1, day: 5)),
      ("ko_KR", "유효기간 27.01.02", LocalDate(year: 2027, month: 1, day: 2)),
      // 한글 쿠폰은 연·월·일이 그럴듯하지 않아도 일·월·연으로 바꿔 읽지 않는다(2040-05-26 이 아니다).
      ("ko_KR", "유효기간 26.05.40", nil),
      // 13 이상으로 시작하고 한글이 없으면 지역과 상관없이 두 해석이 다 그럴듯할 때 비운다
      // (유럽식 "31.12.26" 을 2031-12-26 으로, 한국식 "26/12/31" 을 2031-12-26 으로 읽지 않는다).
      ("ko_KR", "Expires 26/12/31", nil),
      ("en_US", "Expires 26/12/31", nil),
      ("en_GB", "Expires 31/12/26", nil),
      ("en_US", "Expires 31.12.26", nil),
      ("ko_KR", "Expires 31.12.26", nil),
      ("en_KR", "Expires 31.12.26", nil),
      ("de_DE", "Expires 26-12-31", nil),
      // 한 해석만 그럴듯하면 그것(일·월·연의 2010년은 연도로 빠진다).
      ("en_GB", "Expires 27/03/10", LocalDate(year: 2027, month: 3, day: 10)),
      ("en_US", "Expires 26.01.05", LocalDate(year: 2026, month: 1, day: 5)),
      ("de_DE", "Expires 32.12.26", LocalDate(year: 2032, month: 12, day: 26)),
      ("en_US", "Expires 13/12/40", LocalDate(year: 2040, month: 12, day: 13)),
      ("en_US", "Expires 31/13/26", nil),
      // 점 뒤만 띄어 쓴 한국식 "yy. M. d." 도 같은 규칙으로 읽는다.
      ("ko_KR", "유효기간 26. 12. 31", LocalDate(year: 2026, month: 12, day: 31)),
      ("ko_KR", "유효기간 26. 12. 31.", LocalDate(year: 2026, month: 12, day: 31)),
      ("ko_KR", "유효기간 26. 1. 5", LocalDate(year: 2026, month: 1, day: 5)),
      ("en_GB", "유효기간 26. 12. 31", LocalDate(year: 2026, month: 12, day: 31)),
      ("de_DE", "Expires 31. 12. 26", nil),
      ("de_DE", "Expires 05. 01. 26", LocalDate(year: 2026, month: 1, day: 5)),
    ]
  )
  func readsTwoDigitYearDateByRegion(_ locale: String, text: String, expected: LocalDate?) {
    let calendar = Self.calendar(locale: locale)
    #expect(self.extract([self.line(text)], calendar: calendar).expiryDate == expected)
  }

  @Test("두 자리 연도의 한글 여부는 날짜 줄이 아니라 이미지의 모든 줄로 본다")
  func readsKoreanTextFromAllLines() {
    let calendar = Self.calendar(locale: "en_GB")
    let korean = [self.line("아메리카노 T", y: 0.3), self.line("Expires 31.12.26", y: 0.5)]
    #expect(self.extract(korean, calendar: calendar).expiryDate == LocalDate(year: 2031, month: 12, day: 26))
    // 한글 한 글자는 OCR 이 잘못 만들 수 있어 한국 쿠폰으로 보지 않는다.
    let oneSyllable = [self.line("Latte 가", y: 0.3), self.line("Expires 31.12.26", y: 0.5)]
    #expect(self.extract(oneSyllable, calendar: calendar).expiryDate == nil)
  }

  @Test("일이 달력에 없는 날짜는 다른 순서로 바꿔 읽지 않는다")
  func doesNotReorderInvalidDay() {
    // 연·월·일 지역에서 "26.02.30" 을 2030-02-26 으로 바꿔 읽지 않는다(일·월·연 지역에서는 그것이 지역 순서의 첫 해석이다).
    #expect(self.extract([self.line("유효기간 26.02.30")], calendar: Self.calendar(locale: "ko_KR")).expiryDate == nil)
    for locale in ["ko_KR", "en_US", "en_GB"] {
      let calendar = Self.calendar(locale: locale)
      #expect(self.extract([self.line("Expires 02/30/2026")], calendar: calendar).expiryDate == nil)
    }
  }

  @Test("지역이 없는 달력은 연·월·일(월이 일보다 앞) 순서다")
  func defaultsToYearMonthDayWithoutLocale() {
    #expect(DateMention.Order(locale: nil) == .yearMonthDay)
    #expect(DateMention.Order(locale: Locale(identifier: "")) == .yearMonthDay)
    #expect(DateMention.Order(locale: Locale(identifier: "en_US")) == .monthDayYear)
    #expect(DateMention.Order(locale: Locale(identifier: "en_GB")) == .dayMonthYear)
    #expect(DateMention.Order(locale: Locale(identifier: "ko_KR")) == .yearMonthDay)
  }

  @Test("한국어 날짜는 지역과 상관없이 결과가 같다", arguments: ["en_US", "en_GB", "de_DE", "ko_KR"])
  func keepsKoreanDatesInAnyRegion(_ locale: String) {
    let calendar = Self.calendar(locale: locale)
    let end = LocalDate(year: 2026, month: 12, day: 31)
    for text in [
      "유효기간 2026.12.31", "유효기간 26.12.31", "유효기간 26/12/31", "유효기간 26. 12. 31", "유효기간 2026년 12월 31일",
      "유효기간 26년 12월 31일", "유효기간 2026.01.01 ~ 12월 31일",
    ] {
      #expect(self.extract([self.line(text)], calendar: calendar).expiryDate == end, "\(text)")
    }
  }

  // MARK: - 영문 날짜 모양

  @Test(
    "영문 월 이름 날짜를 읽는다",
    arguments: [
      "Dec 31, 2026", "Dec. 31 2026", "December 31st, 2026", "31 Dec 2026", "31st December, 2026", "2026 Dec 31",
      "DEC 31 2026",
    ]
  )
  func readsEnglishMonthDate(_ text: String) {
    #expect(self.extract([line("Expires \(text)")]).expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test("앞 숫자가 일·월 모양으로 붙어도 연도까지 읽은 영문 날짜를 쓴다", arguments: ["$25 Dec 31, 2026", "23:59 Dec 31, 2026"])
  func prefersEnglishDateWithYear(_ text: String) {
    let mentions = DateMention.mentions(in: text)
    #expect(mentions.count == 1)
    #expect(mentions.first.map { [$0.year, $0.month, $0.day] } == [2026, 12, 31])
    #expect(self.extract([line("Expires \(text)")]).expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test(
    "연도 없는 영문 날짜 앞에 숫자가 붙어 일을 알 수 없으면 비운다",
    arguments: ["Expires: $25 Dec 31", "Expires 10:30 Dec 31", "Expires 31 Dec 25 items"]
  )
  func clearsAmbiguousYearlessEnglishDate(_ text: String) {
    #expect(self.extract([line(text)]).expiryDate == nil)
  }

  @Test(
    "연도 뒤에 쿠폰 번호 묶음이 이어지면 연도를 알 수 없어 비운다",
    arguments: [
      "Expires Dec 31 2034 5678 9012", "Expires 31 Dec 2034-5678-9012", "Expires 10:30 Dec 31 2026 1234 5678",
      "Expires $25 Dec 31 2034 5678 9012",
    ]
  )
  func clearsYearFollowedByCouponNumber(_ text: String) {
    #expect(self.extract([line(text)]).expiryDate == nil)
  }

  @Test("연도 뒤 시각·기간은 연도를 막지 않는다", arguments: ["Expires Dec 31, 2026 11:59 PM", "Expires 1 Dec 2026 - 31 Dec 2026"])
  func keepsYearFollowedByTimeOrRange(_ text: String) {
    #expect(self.extract([line(text)]).expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test("일이 1~31 밖인 영문 월 날짜는 날짜가 아니다")
  func ignoresEnglishDateWithInvalidDay() {
    #expect(DateMention.mentions(in: "59 Dec").isEmpty)
    #expect(DateMention.mentions(in: "Dec 45").isEmpty)
  }

  @Test("연도 없는 영문 월 날짜는 기준일 뒤 처음 오는 날짜다")
  func readsYearlessEnglishDate() {
    #expect(self.extract([line("Expires Dec 31")]).expiryDate == LocalDate(year: 2026, month: 12, day: 31))
    #expect(self.extract([line("Expires 3 Jan")]).expiryDate == LocalDate(year: 2027, month: 1, day: 3))
  }

  @Test("영문 낱말 속 월 이름·월과 연도만·쿠폰 번호 앞 월 이름은 날짜가 아니다")
  func ignoresEnglishMonthLookalikes() {
    #expect(DateMention.mentions(in: "decaf 3").isEmpty)
    #expect(DateMention.mentions(in: "E-Mart 24").isEmpty)
    #expect(DateMention.mentions(in: "Dec 2026").isEmpty)
    let withCoupon = DateMention.mentions(in: "Dec 31 1234 5678")
    #expect(withCoupon.count == 1)
    #expect(withCoupon.first?.year == nil)
  }

  @Test("연도가 끝인 숫자 날짜 모양이 더 긴 숫자열의 일부면 날짜가 아니다")
  func ignoresYearLastDateInsideNumber() {
    #expect(DateMention.mentions(in: "010-12-34-5678").isEmpty)
    #expect(DateMention.mentions(in: "1-12-31-2026").isEmpty)
    #expect(DateMention.mentions(in: "12/31/2026.").count == 1)
  }

  // MARK: - 교환처

  @Test(
    "영어 교환처 라벨 값을 읽는다",
    arguments: ["Redeem at: Kipsy Coffee", "Redeemable at Kipsy Coffee", "Valid at Kipsy Coffee", "Use at Kipsy Coffee"]
  )
  func readsEnglishPlaceLabel(_ text: String) {
    #expect(self.extract([line(text)]).redemptionPlace == "Kipsy Coffee")
  }

  @Test("영어 교환처 라벨 아래 줄의 값을 읽는다")
  func readsEnglishPlaceBelowLabel() {
    #expect(self.extract([line("Redeem at", y: 0.5), line("Kipsy Coffee", y: 0.55)]).redemptionPlace == "Kipsy Coffee")
  }

  @Test("값 뒤 괄호의 영어 안내는 떼고 읽는다")
  func readsEnglishPlaceBeforeNoticeRemark() {
    #expect(self.extract([line("Valid at Kipsy Coffee (excluding airports)")]).redemptionPlace == "Kipsy Coffee")
  }

  @Test(
    "영어 안내문은 교환처가 아니다",
    arguments: [
      "Redeem at participating locations", "Redeem at any Kipsy store", "Valid at all US stores",
      "Not valid at airport stores", "Use at select stores nationwide", "Redeem at: see terms",
      // 결제 단계·시점은 장소가 아니다.
      "Redeem at checkout", "Use at checkout", "Valid at time of purchase", "Redeem at register", "Use at payment",
      "Redeem at: Online",
    ]
  )
  func ignoresEnglishNotice(_ text: String) {
    #expect(self.extract([line(text)]).redemptionPlace == nil)
  }

  @Test("Valid at 과 Valid until 은 서로 다른 라벨이다")
  func separatesValidAtFromValidUntil() {
    let info = self.extract([line("Valid at Kipsy Coffee", y: 0.4), line("Valid until 12/31/2026", y: 0.5)])
    #expect(info.redemptionPlace == "Kipsy Coffee")
    #expect(info.expiryDate == LocalDate(year: 2026, month: 12, day: 31))
  }

  @Test("교환처 라벨 아래의 영어 다른 항목 줄은 값이 아니다", arguments: ["Balance $25.00", "Card Number 0000 0000"])
  func ignoresEnglishOtherItemBelowPlaceLabel(_ below: String) {
    #expect(self.extract([line("Redeem at", y: 0.5), line(below, y: 0.55)]).redemptionPlace == nil)
  }

  @Test("영어 라벨로 시작하는 낱말의 상호는 모델 교환처 답으로 받는다", arguments: ["Express Mart", "Expedia"])
  func acceptsModelPlaceStartingLikeEnglishLabel(_ place: String) {
    let filled = GifticonExtractor.filling(
      GifticonInfo(expiryDate: nil, redemptionPlace: nil),
      with: GifticonModelAnswer(expiryText: nil, redemptionPlace: place),
      from: [line(place, y: 0.3), line("Thank you!", y: 0.5)],
      referenceDate: Self.referenceDate,
      calendar: Self.calendar
    )
    #expect(filled.redemptionPlace == place)
  }

  @Test("영어 라벨 낱말로 시작하는 모델 교환처 답은 받지 않는다", arguments: ["Expires", "Exp. Date", "Redeem at"])
  func rejectsModelPlaceStartingWithEnglishLabel(_ answer: String) {
    let filled = GifticonExtractor.filling(
      GifticonInfo(expiryDate: nil, redemptionPlace: nil),
      with: GifticonModelAnswer(expiryText: nil, redemptionPlace: answer),
      from: [line(answer, y: 0.3)],
      referenceDate: Self.referenceDate,
      calendar: Self.calendar
    )
    #expect(filled.redemptionPlace == nil)
  }

  // MARK: - 도우미

  static func calendar(locale: String) -> Calendar {
    var calendar = Self.calendar
    calendar.locale = Locale(identifier: locale)
    return calendar
  }

  func extract(_ lines: [RecognizedTextLine], calendar: Calendar) -> GifticonInfo {
    GifticonExtractor.extract(from: lines, referenceDate: Self.referenceDate, calendar: calendar)
  }
}
