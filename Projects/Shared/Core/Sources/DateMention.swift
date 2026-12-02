import Foundation

/// 텍스트에 적힌 날짜 하나 (docs/ARCHITECTURE.md §4 기프티콘 추출). 연도를 생략할 수 있어 기간의 다른 날짜나 기준일을 보고 `LocalDate` 로 정한다.
struct DateMention {
  let match: Regex<AnyRegexOutput>.Match
  /// 적힌 연도. 두 자리 연도는 2000년대로 본다. 생략했으면 nil.
  let year: Int?
  let month: Int
  let day: Int

  /// 연도를 생략한 날짜를 찾을 때 기준 연도부터 살펴보는 햇수. 2월 29일도 다음 윤년까지 찾는다.
  private static let maximumYearSearch = 8

  /// 숫자만 적은 날짜에서 연·월·일을 읽는 순서. 기기 지역의 날짜 순서(`init(locale:)`)로 정한다.
  enum Order: Sendable, CaseIterable {
    case yearMonthDay
    case monthDayYear
    case dayMonthYear

    /// 지역의 날짜 형식("M/d/y", "dd/MM/y", "y. M. d.")에서 연·월·일이 처음 나오는 순서.
    /// 지역이 없거나 비었거나(언어 없는 루트 지역) 형식을 읽지 못하면 연·월·일이다(한국과 같고 월이 일보다 앞이다).
    init(locale: Locale?) {
      guard let locale, !locale.identifier.isEmpty,
            let format = DateFormatter.dateFormat(fromTemplate: "yMd", options: 0, locale: locale),
            let year = format.firstIndex(of: "y"), let month = format.firstIndex(of: "M"),
            let day = format.firstIndex(of: "d")
      else {
        self = .yearMonthDay
        return
      }
      if day < month {
        self = .dayMonthYear
      } else if month < year {
        self = .monthDayYear
      } else {
        self = .yearMonthDay
      }
    }

    var isMonthBeforeDay: Bool {
      self != .dayMonthYear
    }

    /// 적힌 순서의 세 숫자를 이 순서로 읽은 연·월·일.
    func reading(_ numbers: [Int]) -> Reading {
      switch self {
      case .yearMonthDay: Reading(year: numbers[0], month: numbers[1], day: numbers[2])
      case .monthDayYear: Reading(year: numbers[2], month: numbers[0], day: numbers[1])
      case .dayMonthYear: Reading(year: numbers[2], month: numbers[1], day: numbers[0])
      }
    }
  }

  /// 숫자 날짜 하나를 한 순서로 읽은 연·월·일.
  struct Reading {
    let year: Int
    let month: Int
    let day: Int

    /// 월이 1~12, 일이 1~31 인지(달력에 있는지는 보지 않는다).
    var isPlausible: Bool {
      (1 ... 12).contains(self.month) && (1 ... 31).contains(self.day)
    }

    /// 두 자리 연도가 13 이상(2013년 이후)인지. 빗금 두 자리 연도 해석에서 2000~2012년은 쿠폰 날짜로 보지 않는다.
    var isCouponYear: Bool {
      self.year > 12
    }
  }

  /// 숫자만 적어 월·일 순서가 모호한 날짜("03/04/2027", "01/02/26")를 읽는 순서.
  /// 추출 진입점(`GifticonExtractor.extract`·`filling`)이 넘겨받은 달력의 지역으로 정해 그 호출 안에서만 묶는다(`withOrder(of:_:)`).
  /// 날짜를 찾는 함수가 여러 겹의 규칙 함수 안에서 불려 인자로 넘기면 모든 규칙 함수의 모양이 바뀌므로, 호출 범위로 묶는
  /// 태스크 로컬 값으로 둔다. 묶지 않은 호출(날짜가 있는지만 보는 판정, 테스트의 직접 호출)은 기본값(연·월·일, 월이 일보다 앞)을 쓴다.
  @TaskLocal static var order: Order = .yearMonthDay

  /// `calendar` 의 지역 날짜 순서로 `order` 를 묶고 `body` 를 실행한다.
  static func withOrder<T>(of calendar: Calendar, _ body: () throws -> T) rethrows -> T {
    try self.$order.withValue(Order(locale: calendar.locale), operation: body)
  }

  /// 원문에서 날짜 모양을 찾는다. 적힌 순서이고 서로 겹치지 않는다(겹치면 연도를 읽은 것, 앞에서 시작한 것, 긴 것 순, `isBefore`).
  /// - 연도가 앞인 숫자 날짜("2026.12.31", "26-12-31", "2026. 12. 31", "2026년 12월 31일")와 "12월 31일".
  /// - 연도가 끝인 숫자 날짜("12/31/2026", "31.12.2026"). 월·일 중 하나로만 읽히면 그것, 둘 다 되면 `order` 다.
  /// - 영문 월 이름 날짜("Dec 31, 2026", "December 31st 2026", "Dec 31", "31 Dec 2026", "31st December", "2026 Dec 31").
  ///   월 이름 앞이 영문자이거나("decaf 3") 뒤에 영문자가 붙으면("Mart 24") 아니다. 월과 연도만("Dec 2026")은 날짜가 아니다.
  /// 날짜 안의 공백은 허용하고, 앞뒤가 숫자에 바로 붙은 것(쿠폰 번호처럼 더 긴 숫자열의 일부)은 건너뛴다.
  /// 공백은 경계로 남으므로 "2026.12.31 23:59" 의 시각은 날짜를 막지 않는다.
  static func mentions(in text: String) -> [DateMention] {
    let order = self.order
    let found = self.yearFirstMentions(in: text, order: order) + self.yearLastMentions(in: text, order: order)
      + self.englishMentions(in: text)
    var result: [DateMention] = []
    for mention in found.sorted(by: Self.isBefore)
      where !result.contains(where: { $0.match.range.overlaps(mention.match.range) })
    {
      result.append(mention)
    }
    return result.sorted { $0.match.range.lowerBound < $1.match.range.lowerBound }
  }

  /// 겹치는 후보 중 남길 순서: 연도를 읽은 것, 앞에서 시작한 것, 긴 것 순이다.
  /// 연도를 먼저 보는 것은 앞 숫자가 일·월 모양으로 잘못 붙은 후보("$25 Dec 31, 2026" 의 "25 Dec")가 진짜 날짜를 가리지 않게 하려는 것이다.
  private static func isBefore(_ lhs: DateMention, _ rhs: DateMention) -> Bool {
    if (lhs.year == nil) != (rhs.year == nil) {
      return lhs.year != nil
    }
    let (left, right) = (lhs.match.range, rhs.match.range)
    return left.lowerBound != right.lowerBound ? left.lowerBound < right.lowerBound : left.upperBound > right.upperBound
  }

  private init(match: Regex<AnyRegexOutput>.Match, year: Int?, month: Int, day: Int) {
    self.match = match
    self.year = year
    self.month = month
    self.day = day
  }

  // MARK: - 숫자 날짜

  /// 연도가 앞인 숫자 날짜와 "12월 31일".
  private static func yearFirstMentions(in text: String, order: Order) -> [DateMention] {
    // "2026년 12월 31일까지"처럼 뒤에 붙은 말을 보도록 "일"까지 날짜에 넣는다. "일"이 없으면 뒤 공백은 넣지 않는다.
    let pattern =
      #/(\d{4}|\d{2})\s*[./\-년]\s*(\d{1,2})\s*[./\-월]\s*(\d{1,2})(?:\s*일)?|(\d{1,2})\s*월\s*(\d{1,2})\s*일/#
    return text.matches(of: Regex<AnyRegexOutput>(pattern))
      .filter { self.isSeparated($0.range, in: text) }
      .compactMap { match in
        let output = match.output
        func number(_ index: Int) -> Int? {
          output[index].substring.flatMap { Int($0) }
        }
        if let first = number(1), let second = number(2), let third = number(3) {
          guard first < 100 else {
            return DateMention(match: match, year: first, month: second, day: third)
          }
          // 두 자리 연도는 "26.12.31" 처럼 같은 구분 기호로 붙여 쓴 것과 "26년 12월 31일" 만 날짜로 본다
          // ("01.01 - 12.31" 을 2001-01-12 로 읽지 않는다).
          guard self.isUnambiguousTwoDigitYearDate(output[0].substring ?? "") else { return nil }
          guard let reading = self.twoDigitYearReading(
            [first, second, third],
            text: output[0].substring ?? "",
            order: order
          )
          else { return nil }
          return DateMention(match: match, year: 2000 + reading.year, month: reading.month, day: reading.day)
        }
        guard let month = number(4), let day = number(5) else { return nil }
        return DateMention(match: match, year: nil, month: month, day: day)
      }
  }

  /// 두 자리 연도 세 묶음을 읽은 연·월·일. 모호해 정할 수 없으면 nil(날짜로 보지 않는다).
  /// - "년"·"월"을 적었거나 구분 기호가 점·줄표면("26.12.31", "26-12-31") 연·월·일이다(한국·ISO 식. 기존 결과 그대로).
  /// - 빗금이면("12/31/26", "31/12/26", "26/12/31") 첫 숫자로 후보를 나눈다. 어느 분기든 연도가 2000~2012년(두 자리 12 이하)인
  ///   해석은 쿠폰 날짜로 보지 않아 후보에서 뺀다(`isCouponYear`).
  ///   - 12 이하: 월·일·연과 일·월·연(연·월·일이면 2000~2012년이라 빠진다). 미국·영국식이 섞이는 자리라
  ///     지역의 월·일 순서(한국·미국은 월이 앞)를 따르고, 그 해석이 그럴듯하지 않으면 다른 해석이 그럴 때 그것이다.
  ///   - 13 이상: 연·월·일(한국식 "26/12/31")과 일·월·연(영국식 "31/12/26"). 어느 지역에서든 섞여 들어올 수 있고 틀리면 몇 년
  ///     어긋나므로 지역 순서로 고르지 않는다. 한 해석만 그럴듯할 때 그것이고, 둘 다 그럴듯하면 비운다(틀린 날짜보다 비운다).
  ///     한국식 "26/01/05" 의 일·월·연(2005-01-26)은 연도로 빠져 2026-01-05 다.
  /// 일이 달력에 없는("26.02.30") 것은 다른 순서로 바꿔 읽지 않는다(틀린 날짜가 된다).
  private static func twoDigitYearReading(_ numbers: [Int], text: Substring, order: Order) -> Reading? {
    guard !text.contains("년"), !text.contains("월"), text.contains("/") else {
      return Order.yearMonthDay.reading(numbers)
    }
    let startsWithMonthOrDay = numbers[0] <= 12
    let candidates: [Order] = startsWithMonthOrDay ? [.monthDayYear, .dayMonthYear] : [.yearMonthDay, .dayMonthYear]
    if startsWithMonthOrDay {
      let preferred: Order = order.isMonthBeforeDay ? .monthDayYear : .dayMonthYear
      if preferred.reading(numbers).isPlausible, preferred.reading(numbers).isCouponYear {
        return preferred.reading(numbers)
      }
    }
    let plausible = candidates.map { $0.reading(numbers) }.filter { $0.isPlausible && $0.isCouponYear }
    return plausible.count == 1 ? plausible[0] : nil
  }

  /// 두 자리 연도 날짜로 읽어도 되는지: 공백 없이 같은 구분 기호 둘로 이었거나("26.12.31") "년"·"월"을 모두 적었다("26년 12월 31일").
  private static func isUnambiguousTwoDigitYearDate(_ text: Substring) -> Bool {
    if text.contains("년"), text.contains("월") {
      return true
    }
    let separators = text.filter { !$0.isNumber && $0 != "일" }
    return separators.count == 2 && Set(separators).count == 1
  }

  /// 연도(네 자리)가 끝인 숫자 날짜("12/31/2026", "31.12.2026", "1 - 2 - 2027"). 두 구분 기호가 같아야 한다.
  /// 앞이나 뒤에 숫자나 숫자로 이어지는 구분 기호가 붙으면 더 긴 숫자열(전화번호·쿠폰 번호)의 일부라 아니다.
  /// 월·일 중 한 해석만 월 1~12·일 1~31 이면 그것, 둘 다면 `order` 의 월·일 순서다. 둘 다 아니면 날짜가 아니다.
  /// 일이 달력에 없는 해석("02/30/2026")도 해석으로 남겨 쓰이지 않게 한다(다른 순서로 바꿔 읽지 않는다).
  private static func yearLastMentions(in text: String, order: Order) -> [DateMention] {
    let pattern = #/(\d{1,2})\s*([./\-])\s*(\d{1,2})\s*([./\-])\s*(\d{4})/#
    return text.matches(of: Regex<AnyRegexOutput>(pattern)).compactMap { match in
      let output = match.output
      guard let firstSeparator = output[2].substring, firstSeparator == output[4].substring,
            self.isSeparated(match.range, in: text, joiners: "./-"),
            let first = self.number(output[1]), let second = self.number(output[3]), let year = self.number(output[5])
      else { return nil }
      let monthFirst = Order.monthDayYear.reading([first, second, year])
      let dayFirst = Order.dayMonthYear.reading([first, second, year])
      let readings = (order.isMonthBeforeDay ? [monthFirst, dayFirst] : [dayFirst, monthFirst]).filter(\.isPlausible)
      guard let reading = readings.first else { return nil }
      return DateMention(match: match, year: year, month: reading.month, day: reading.day)
    }
  }

  private static func number(_ element: AnyRegexOutput.Element) -> Int? {
    element.substring.flatMap { Int($0) }
  }

  /// 앞뒤가 숫자에 바로 붙지 않았는지. `joiners` 의 기호는 그 너머가 숫자일 때 이어진 것으로 본다("12/31/2026." 은 날짜).
  private static func isSeparated(_ range: Range<String.Index>, in text: String, joiners: String = "") -> Bool {
    let before = range.lowerBound == text.startIndex ? nil : text.index(before: range.lowerBound)
    let beforeJoined = before.map { index in
      text[index].isNumber || joiners.contains(text[index]) && index > text.startIndex
        && text[text.index(before: index)].isNumber
    } ?? false
    let after = range.upperBound == text.endIndex ? nil : range.upperBound
    let afterJoined = after.map { index in
      let next = text.index(after: index)
      return text[index].isNumber || joiners.contains(text[index]) && next < text.endIndex && text[next].isNumber
    } ?? false
    return !beforeJoined && !afterJoined
  }

  // MARK: - 영문 월 이름 날짜

  /// 영문 월 이름 날짜. 월 이름 앞이 영문자·숫자면 다른 낱말이나 숫자열의 일부라 아니다(한글 뒤 "유효Dec 31" 은 날짜다).
  /// 연도는 2000년대 네 자리만 읽고, 뒤에 네 자리 숫자 묶음이 이어지면 쿠폰 번호의 첫 묶음일 수 있어 연도로 읽지 않는다
  /// ("Dec 31 1234 5678" 은 연도 없는 날짜, "Dec 31 2034 5678 9012" 는 연도를 알 수 없어 날짜가 아니다).
  /// 연도 없는 일·월 후보와 월·일 후보가 겹치면("$25 Dec 31") 어느 숫자가 일인지 몰라 날짜가 아니다.
  /// 월·일·연("Dec 31, 2026"), 일·월·연("31 Dec 2026"), 연·월·일("2026 Dec 31") 세 모양이다.
  private static func englishMentions(in text: String) -> [DateMention] {
    let monthFirst = #/
      (?i)(january|february|march|april|may|june|july|august|september|sept|october|november|december
        |jan|feb|mar|apr|jun|jul|aug|sep|oct|nov|dec)(?![a-z])
      \.?\s*(\d{1,2})(?:st|nd|rd|th)?(?![a-z\d])
      (?:\s*,?\s*(20\d{2})(?!\d)(?![-–]?\d{4})(?!\s+\d{4}))?
    /#
    let dayFirst = #/
      (?i)(\d{1,2})(?:st|nd|rd|th)?\s*(?:of\s+)?
      (january|february|march|april|may|june|july|august|september|sept|october|november|december
        |jan|feb|mar|apr|jun|jul|aug|sep|oct|nov|dec)(?![a-z])
      \.?(?:\s*,?\s*(20\d{2})(?!\d)(?![-–]?\d{4})(?!\s+\d{4}))?
    /#
    let yearFirst = #/
      (?i)(20\d{2})\s*[,./\-]?\s*
      (january|february|march|april|may|june|july|august|september|sept|october|november|december
        |jan|feb|mar|apr|jun|jul|aug|sep|oct|nov|dec)(?![a-z])
      \.?\s*(\d{1,2})(?:st|nd|rd|th)?(?![a-z\d])
    /#
    let shapes = [
      EnglishShape(regex: Regex(monthFirst), year: 3, month: 1, day: 2),
      EnglishShape(regex: Regex(dayFirst), year: 3, month: 2, day: 1),
      EnglishShape(regex: Regex(yearFirst), year: 1, month: 2, day: 3),
    ]
    // 후보마다 연도를 알 수 없어 버릴지(`isUnknownYear`)를 표시만 하고 겹침 판정에는 함께 넣는다. 먼저 지우면 겹칠 상대가 사라져
    // 앞 숫자로 읽은 후보("10:30 Dec 31 2026 1234 5678" 의 "30 Dec")가 혼자 남는다.
    let found = shapes.map { shape in
      text.matches(of: shape.regex).compactMap { match -> EnglishCandidate? in
        let output = match.output
        guard self.isEnglishDateStart(match.range, in: text),
              let month = output[shape.month].substring.flatMap(self.englishMonthNumber),
              let day = self.number(output[shape.day]), (1 ... 31).contains(day)
        else { return nil }
        let mention = DateMention(match: match, year: self.number(output[shape.year]), month: month, day: day)
        // 연도로 읽을 수 있는 네 자리("20xx")가 뒤에 있는데 쿠폰 번호 묶음이 이어져 연도로 읽지 않았으면
        // ("Dec 31 2034 5678 9012") 연도를 모르는 날짜인지 2034년 날짜인지 알 수 없어 날짜로 보지 않는다.
        let isUnknownYear = mention.year == nil
          && text[match.range.upperBound...].prefixMatch(of: #/\s*,?\s*20\d{2}/#) != nil
        return EnglishCandidate(mention: mention, isUnknownYear: isUnknownYear)
      }
    }
    // 연도 없는 일·월 후보와 월·일 후보가 겹치면("$25 Dec 31", "10:30 Dec 31") 앞 숫자가 일인지 뒤 숫자가 일인지 알 수 없어 둘 다 버린다.
    // 상대가 연도를 알 수 없어 버릴 후보여도 겹침으로 센다. 연도를 읽은 후보는 남긴다("$25 Dec 31, 2026" 은 월·일·연이 이긴다, `isBefore`).
    let (monthFirstFound, dayFirstFound) = (found[0], found[1])
    func kept(_ candidates: [EnglishCandidate], against others: [EnglishCandidate]) -> [DateMention] {
      candidates.filter { candidate in
        let overlapsYearless = others.contains {
          $0.mention.year == nil && $0.mention.match.range.overlaps(candidate.mention.match.range)
        }
        return !candidate.isUnknownYear && !(candidate.mention.year == nil && overlapsYearless)
      }.map(\.mention)
    }
    return kept(monthFirstFound, against: dayFirstFound) + kept(dayFirstFound, against: monthFirstFound)
      + found[2].map(\.mention)
  }

  /// 영문 날짜 후보와, 연도를 알 수 없어 버릴 후보인지(겹침 판정에는 넣고 결과에서는 뺀다).
  private struct EnglishCandidate {
    let mention: DateMention
    let isUnknownYear: Bool
  }

  /// 영문 날짜 정규식과 연·월·일 캡처 번호.
  private struct EnglishShape {
    let regex: Regex<AnyRegexOutput>
    let year: Int
    let month: Int
    let day: Int
  }

  /// 앞 글자가 영문자나 숫자가 아닌지.
  private static func isEnglishDateStart(_ range: Range<String.Index>, in text: String) -> Bool {
    guard range.lowerBound > text.startIndex else { return true }
    let before = text[text.index(before: range.lowerBound)]
    return !(before.isASCII && before.isLetter) && !before.isNumber
  }

  private static let englishMonthNumbers = [
    "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11,
    "dec": 12,
  ]

  private static func englishMonthNumber(_ name: Substring) -> Int? {
    self.englishMonthNumbers[String(name.lowercased().prefix(3))]
  }

  // MARK: - 날짜 정하기

  /// 연도가 있으면 그 날짜, 없으면 `base` 이후(같은 날 포함) 처음 오는 그 날짜. 달력에 없거나 연도도 `base` 도 없으면 nil.
  func resolved(onOrAfter base: LocalDate?) -> LocalDate? {
    if let year {
      return LocalDate(year: year, month: self.month, day: self.day)
    }
    guard let base else { return nil }
    return (base.year ... base.year + Self.maximumYearSearch).lazy
      .compactMap { LocalDate(year: $0, month: self.month, day: self.day) }
      .first { $0 >= base }
  }
}
