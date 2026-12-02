import Foundation

/// 두 자리 연도 숫자 날짜("26.12.31"·"31/12/26"·"26. 12. 31")를 읽는 규칙(docs/ARCHITECTURE.md §4 기프티콘 추출).
extension DateMention {
  /// 날짜를 찾는 이미지의 OCR 줄에 한글이 있는지(`hasKoreanText(_:)`). 13 이상으로 시작하는 두 자리 연도("26.12.31"·"31/12/26")는
  /// 한국식 연·월·일과 영국·유럽식 일·월·연을 모양으로 구별할 수 없어 이 값으로 정한다(`twoDigitYearReading`).
  /// `order` 와 같은 이유로 태스크 로컬 값이고, 묶지 않은 호출은 한글 없음(모호하면 날짜로 보지 않음)이다.
  @TaskLocal static var isKoreanText = false

  /// 한국 쿠폰으로 볼 한글 음절 수. OCR 이 그림에서 한글 한 글자를 잘못 만들어 내도 한국 쿠폰으로 보지 않게 2자로 둔다.
  private static let minimumHangulCount = 2

  /// `lines` 에 한글 음절이 `minimumHangulCount` 자 이상 있는지.
  static func hasKoreanText(_ lines: [RecognizedTextLine]) -> Bool {
    var count = 0
    for line in lines {
      count += line.text.count(where: \.isHangul)
      if count >= self.minimumHangulCount {
        return true
      }
    }
    return false
  }

  /// `calendar` 의 지역 날짜 순서로 `order` 를, `lines` 의 한글 여부로 `isKoreanText` 를 묶고 `body` 를 실행한다.
  /// `calendar` 가 nil 이면 `order` 는 기본값이다(날짜가 있는지만 보는 판정).
  static func withContext<T>(
    calendar: Calendar?,
    lines: [RecognizedTextLine],
    _ body: () throws -> T
  ) rethrows -> T {
    try self.$order.withValue(Order(locale: calendar?.locale)) {
      try self.$isKoreanText.withValue(self.hasKoreanText(lines), operation: body)
    }
  }

  /// 두 자리 연도 세 묶음을 읽은 연·월·일. 모호해 정할 수 없으면 nil(날짜로 보지 않는다). 구분 기호(점·줄표·빗금)는 보지 않는다.
  /// - "년"·"월"을 적었으면("26년 12월 31일") 연·월·일이다.
  /// - 연도가 2000~2012년(두 자리 12 이하)인 해석은 쿠폰 날짜로 보지 않아 후보에서 뺀다(`isCouponYear`).
  /// - 첫 숫자가 12 이하("12/31/26", "12-01-26", "05.01.26"): 월·일·연과 일·월·연(연·월·일이면 2000~2012년이라 빠진다).
  ///   미국·영국식이 섞이는 자리라 지역의 월·일 순서(한국·미국은 월이 앞)를 따르고, 그 해석이 그럴듯하지 않으면 다른 해석이 그럴 때 그것이다.
  /// - 첫 숫자가 13 이상: 연·월·일(한국식 "26.12.31", 한국 5년 쿠폰 "31.12.26" 은 2031-12-26)과 일·월·연(영국·유럽식 "31/12/26")은
  ///   모양으로 구별할 수 없고, 틀리면 몇 년 어긋난다. 기기 지역보다 쿠폰 글자가 더 나은 단서라 OCR 줄에 한글이 있으면(`isKoreanText`)
  ///   연·월·일이다(한국 쿠폰은 일·월·연으로 쓰지 않으므로 그 해석으로 바꿔 읽지 않는다). 한글이 없으면 한 해석만 그럴듯할 때 그것이고,
  ///   둘 다 그럴듯하면 비운다(틀린 날짜보다 비운다). "27/03/10" 의 일·월·연(2010-03-27)은 연도로 빠져 2027-03-10 이다.
  /// 일이 달력에 없는("26.02.30") 것은 다른 순서로 바꿔 읽지 않는다(틀린 날짜가 된다).
  static func twoDigitYearReading(
    _ numbers: [Int],
    text: Substring,
    order: Order,
    isKoreanText: Bool
  ) -> Reading? {
    guard !text.contains("년"), !text.contains("월") else {
      return Order.yearMonthDay.reading(numbers)
    }
    guard numbers[0] <= 12 else {
      if isKoreanText {
        return Order.yearMonthDay.reading(numbers)
      }
      let plausible = [Order.yearMonthDay, .dayMonthYear].map { $0.reading(numbers) }
        .filter { $0.isPlausible && $0.isCouponYear }
      return plausible.count == 1 ? plausible[0] : nil
    }
    let preferred: Order = order.isMonthBeforeDay ? .monthDayYear : .dayMonthYear
    if preferred.reading(numbers).isPlausible, preferred.reading(numbers).isCouponYear {
      return preferred.reading(numbers)
    }
    let plausible = [Order.monthDayYear, .dayMonthYear].map { $0.reading(numbers) }
      .filter { $0.isPlausible && $0.isCouponYear }
    return plausible.count == 1 ? plausible[0] : nil
  }

  /// 두 자리 연도 날짜로 읽어도 되는지: 공백 없이 같은 구분 기호 둘로 이었거나("26.12.31"), 점 바로 뒤에만 띄어 썼거나
  /// ("26. 12. 31", 한국식 "yy. M. d."), "년"·"월"을 모두 적었다("26년 12월 31일").
  /// 줄표·빗금을 띄어 쓴 것과 점 앞의 공백은 아니다("01.01 - 12.31" 을 날짜로 읽지 않는다).
  static func isUnambiguousTwoDigitYearDate(_ text: Substring) -> Bool {
    if text.contains("년"), text.contains("월") {
      return true
    }
    if text.wholeMatch(of: #/\d{2}\.\s*\d{1,2}\.\s*\d{1,2}(?:\s*일)?/#) != nil {
      return true
    }
    let separators = text.filter { !$0.isNumber && $0 != "일" }
    return separators.count == 2 && Set(separators).count == 1
  }
}
