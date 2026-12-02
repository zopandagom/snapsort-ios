import Foundation

/// 캡처 이미지에서 읽은, 바로 행동할 수 있는 값. 찾지 못하면 빈 배열이다.
public struct CaptureInfo: Sendable, Hashable {
  /// 주소. 지도 앱 열기에 쓴다.
  public let addresses: [CapturedText]
  /// 택배 송장번호. 복사에 쓴다.
  public let trackingNumbers: [CapturedText]
  /// 은행 계좌번호. 복사에 쓴다.
  public let accountNumbers: [CapturedText]

  public init(addresses: [CapturedText], trackingNumbers: [CapturedText], accountNumbers: [CapturedText]) {
    self.addresses = addresses
    self.trackingNumbers = trackingNumbers
    self.accountNumbers = accountNumbers
  }
}

/// OCR 줄에서 찾은 값 하나.
public struct CapturedText: Sendable, Hashable {
  /// 원문 그대로의 값(번호의 하이픈 포함).
  public let text: String
  /// 값을 찾은 줄의 순서(입력 배열의 인덱스). 화면이 이미지 위 위치를 보일 때 쓴다.
  public let lineIndex: Int

  public init(text: String, lineIndex: Int) {
    self.text = text
    self.lineIndex = lineIndex
  }
}

/// 저장된 OCR 줄에서 주소·송장번호·계좌번호를 찾는 규칙 (docs/ARCHITECTURE.md §4 캡처 정보 추출).
/// 결과를 저장하지 않고 화면이 필요할 때 부르므로, 규칙을 바꿔도 다시 추출할 저장 행이 없다(버전을 두지 않는다).
/// 주소는 줄마다 찾는다. 한글이 있는 줄은 한국 주소 규칙(`CaptureInfoExtractor+KoreanAddress.swift`)으로 찾고, 찾지 못했거나 한글이 없는 줄은
/// Foundation 의 주소 감지(`NSDataDetector`, 기기 안에서만 동작)로 찾되 한글이 든 결과는 버린다. 주소 감지는 기기 환경에 따라 한국어 주소를
/// 하나도 찾지 못해서(CI 의 iOS 26.5 시뮬레이터에서 확인) 한국어 주소는 환경과 상관없이 같은 결과를 내는 규칙만 쓰고,
/// 감지는 한글 라벨 뒤의 영문 주소("주소: 1 Infinite Loop, …")처럼 한글 없는 주소에만 쓴다.
/// 번호는 키워드(택배사·"송장", 은행·"계좌")가 있는 줄의 번호, 그 줄에 숫자 묶음(영문자와 붙은 "GS25" 같은 것은 빼고)이 없으면
/// 바로 다음 줄이 번호로 시작할 때 그 번호를 쓴다.
/// 키워드는 OCR 이 "운 송 장"처럼 띄워 읽어도 찾도록 공백을 무시하고 소문자로 대조한다.
/// 미국 택배사(UPS·FedEx·USPS)·"tracking" 줄은 그 번호 형식(UPS "1Z…" 18자, 띄어 쓴 FedEx 12·15자리, USPS 20~22자리)도 찾는다
/// (`englishTrackingNumbers`).
/// 키워드는 `ClassificationRules` 키워드 표와 따로 둔다(`scripts/mask-samples.py` 는 그 표만 읽는다).
/// 결과에 사진에서 읽은 텍스트가 들어 있으므로 로그에 남기지 않는다 (docs/CONVENTIONS.md §4).
public enum CaptureInfoExtractor {
  /// 송장번호 키워드. 공백 없이 소문자로 적는다. 한 줄에 계좌 키워드와 함께 있으면 계좌로 본다("택배비 송금 신한은행").
  /// 단 함께 있는 계좌 키워드가 택배사 이름이기도 한 것(`trackingAccountKeywords`, "우체국택배")뿐이면 송장으로 본다.
  static let trackingKeywords = ["운송장", "송장", "택배", "등기번호", "대한통운", "한진", "로젠", "tracking"]
  /// 미국 택배사 이름. 짧아서("ups" ⊂ "groups") 공백을 지우지 않고 영문·숫자 낱말 전체로 대조한다(`hasEnglishCarrier`).
  static let englishCarrierKeywords: Set = ["ups", "fedex", "usps"]
  /// 미국 택배사 번호로 보는 숫자 개수(FedEx 12·15자리, USPS 20~22자리). 띄어 쓴 묶음도 잇는다(`englishTrackingNumbers`).
  static let englishTrackingDigitCounts: Set = [12, 15, 20, 21, 22]
  /// 계좌번호 키워드. 공백 없이 소문자로 적는다. "은행"·"뱅크"가 은행 이름 대부분("국민은행"·"카카오뱅크")을 덮는다.
  static let accountKeywords = ["계좌", "입금", "은행", "뱅크", "농협", "신협", "새마을금고", "우체국", "kb국민", "sc제일"]
  /// 택배사 이름이기도 한 계좌 키워드. 송장 키워드와 함께 있을 때 이것만 있으면 송장으로 본다.
  static let trackingAccountKeywords: Set = ["우체국"]
  /// 은행 이름이 아닌 계좌 키워드. 이것만 있는 줄("입금 후 010-… 로 문자 주세요")에서는 휴대폰 번호를 계좌로 받지 않는다.
  static let nonBankAccountKeywords: Set = ["계좌", "입금"]
  /// 송장·계좌번호로 보는 숫자 개수 범위. 국내 택배 송장(10~13자리)과 은행 계좌(10~14자리)를 덮고,
  /// 날짜("2026-12-31", 8자리)와 대표번호("1588-1234", 8자리)는 빠진다.
  static let numberDigitRange = 10 ... 14

  /// 하이픈으로 이어진 숫자 묶음. 공백으로 나뉜 숫자는 잇지 않는다(다른 숫자와 붙어 자릿수가 틀어진다).
  private static var numberPattern: Regex<Substring> { #/[0-9]+(?:-[0-9]+)*/# }
  /// UPS 송장번호: "1Z" 뒤 영문·숫자 16자. 화면에 띄어 쓴 묶음("1Z 999 AA1 01 2345 6784")도 받는다. 앞뒤 경계는 `englishTrackingNumbers` 가 본다.
  private static var upsPattern: Regex<Substring> { #/(?i)1z(?:[ \-]?[0-9a-z]){16}/# }
  /// 미국 전화번호 모양(3·3·4자리 하이픈, 앞에 국가 번호 "1-" 가 붙은 수신자 부담 번호 "1-800-463-3339" 포함).
  private static var usPhonePattern: Regex<Substring> { #/(?:1-)?[0-9]{3}-[0-9]{3}-[0-9]{4}/# }
  /// 공백이나 하이픈 하나로 이어진 두 자리 이상 숫자 묶음("7489 1234 5678", "9400 1000 0000 0000 0000 00").
  private static var spacedNumberPattern: Regex<Substring> { #/[0-9]{2,}(?:[ \-][0-9]{2,})*/# }

  public static func extract(from textLines: [RecognizedTextLine]) -> CaptureInfo {
    let texts = textLines.map(\.text)
    var trackingNumbers: [CapturedText] = []
    var accountNumbers: [CapturedText] = []
    for (index, text) in texts.enumerated() {
      let normalized = Self.normalizedForKeywords(text)
      let accountKeywords = Set(Self.accountKeywords.filter { normalized.contains($0) })
      let isTracking = (Self.trackingKeywords.contains { normalized.contains($0) } || Self.hasEnglishCarrier(text))
        && accountKeywords.isSubset(of: Self.trackingAccountKeywords)
      guard isTracking || !accountKeywords.isEmpty else { continue }
      let found = Self.numbers(onKeywordLineAt: index, in: texts, isAccount: !isTracking)
      if isTracking {
        trackingNumbers += found
      } else {
        accountNumbers += found
      }
    }
    return CaptureInfo(
      addresses: Self.unique(Self.addresses(in: texts)) { $0.text },
      trackingNumbers: Self.unique(trackingNumbers) { Self.digits($0.text) },
      accountNumbers: Self.unique(accountNumbers) { Self.digits($0.text) }
    )
  }

  /// 줄마다 찾은 주소. 여러 줄에 걸친 주소는 줄마다 찾은 부분만 찾는다.
  private static func addresses(in texts: [String]) -> [CapturedText] {
    // `NSDataDetector` 는 Sendable 이 아니어서 정적 프로퍼티로 두지 않고 부를 때마다 만든다. 주소 타입만으로 만들면 실패하지 않는다.
    let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.address.rawValue)
    return texts.enumerated().flatMap { index, text in
      let korean = text.contains(where: \.isHangul) ? Self.koreanAddresses(in: text) : []
      let found = korean.isEmpty
        ? (detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? []).compactMap {
          Range($0.range, in: text).map { String(text[$0]) }
        }.filter { !$0.contains(where: \.isHangul) }
        : korean
      return found.map { CapturedText(text: $0, lineIndex: index) }
    }
  }

  /// 키워드 줄의 번호. 그 줄에 숫자 묶음이 하나도 없으면 바로 다음 줄이 번호로 시작할 때 그 줄의 번호(라벨 아래에 값을 적는 배치).
  /// 키워드 줄에 숫자가 있는데 번호가 아니면(전화번호·날짜) 그 숫자가 키워드의 값이므로 다음 줄을 보지 않는다.
  /// 영문자와 붙은 숫자는 이름의 일부("GS25 반값택배")라 다음 줄을 막지 않는다.
  /// 휴대폰 번호를 그대로 쓰는 계좌("평생계좌")는 계좌 줄에 은행 이름이 있을 때만 받는다. 다음 줄의 번호는 키워드 줄이나
  /// 그 줄 중 한 곳에 은행 이름이 있으면 받는다("입금 계좌" / "010-1234-5678 신한은행").
  /// 미국 택배사·"tracking" 송장 줄이면(`isEnglishTrackingLine`) 그 줄과 다음 줄에서 미국 번호 형식(`englishTrackingNumbers`)도 찾고,
  /// 한국 규칙이 찾은 번호 중 미국 전화번호 모양("415-555-1234", "1-800-463-3339", `usPhonePattern`)은 뺀다(0 으로 시작하지 않아 `isPhoneNumber` 가
  /// 거르지 못한다).
  /// UPS 번호는 "1" 로 시작해 다음 줄 규칙(숫자로 시작)에 그대로 걸린다.
  private static func numbers(onKeywordLineAt index: Int, in texts: [String], isAccount: Bool) -> [CapturedText] {
    let keywordLineHasBank = isAccount && Self.hasBankName(texts[index])
    let isEnglishTracking = !isAccount && Self.isEnglishTrackingLine(texts[index])
    let lineNumbers = { (text: String, acceptsMobileNumber: Bool) in
      guard isEnglishTracking else { return Self.numbers(in: text, acceptsMobileNumber: acceptsMobileNumber) }
      return Self.englishTrackingNumbers(in: text)
        + Self.numbers(in: text, acceptsMobileNumber: acceptsMobileNumber)
        .filter { $0.wholeMatch(of: Self.usPhonePattern) == nil }
    }
    let onLine = lineNumbers(texts[index], keywordLineHasBank).map { CapturedText(text: $0, lineIndex: index) }
    guard onLine.isEmpty,
          Self.numberGroups(in: texts[index]).isEmpty,
          texts.indices.contains(index + 1)
    else { return onLine }
    let next = texts[index + 1]
    guard next.first?.isASCIIDigit == true else { return [] }
    let acceptsMobileNumber = keywordLineHasBank || (isAccount && Self.hasBankName(next))
    return lineNumbers(next, acceptsMobileNumber).map { CapturedText(text: $0, lineIndex: index + 1) }
  }

  /// 영문·숫자 낱말 중에 미국 택배사 이름이 있는지("UPS Ground", "FedEx:"). "groups"·"cups" 의 "ups" 는 아니다.
  /// 하이픈으로 이은 낱말("Pop-ups", "Pick-ups")도 한 낱말로 봐 택배사가 아니다.
  static func hasEnglishCarrier(_ text: String) -> Bool {
    text.lowercased().split { !($0.isASCIILetter || $0.isASCIIDigit || $0 == "-") }
      .contains { Self.englishCarrierKeywords.contains(String($0)) }
  }

  /// 미국 번호 형식을 찾을 송장 줄: 미국 택배사 이름이나 "tracking" 이 있다.
  private static func isEnglishTrackingLine(_ text: String) -> Bool {
    self.hasEnglishCarrier(text) || self.normalizedForKeywords(text).contains("tracking")
  }

  /// 한 줄의 미국 송장번호: UPS "1Z…"(앞뒤에 영문·숫자가 붙지 않음)와, 띄어 쓰거나 하이픈으로 이은 숫자 묶음 중 숫자 개수가
  /// FedEx·USPS 자릿수(`englishTrackingDigitCounts`)인 가장 긴 앞부분(`longestTrackingPrefix`). 숫자 묶음은 영문자와 붙지 않아야 하고, 한국
  /// 규칙(`numbers(in:acceptsMobileNumber:)`)이
  /// 이미 찾는 붙여 쓴 12자리도 여기서 찾을 수 있다(값이 같으면 `unique` 가 하나로 둔다).
  /// 미국 전화번호("415-555-1234", 10자리)는 자릿수가 달라 걸리지 않는다.
  static func englishTrackingNumbers(in text: String) -> [String] {
    let isBoundary = { (range: Range<String.Index>) in
      ![
        range.lowerBound > text.startIndex ? text[text.index(before: range.lowerBound)] : nil,
        range.upperBound < text.endIndex ? text[range.upperBound] : nil,
      ].contains { $0?.isASCIILetter == true || $0?.isASCIIDigit == true }
    }
    let ups = text.matches(of: self.upsPattern).map(\.range).filter(isBoundary)
    let numbers = text.matches(of: self.spacedNumberPattern)
      .filter { match in isBoundary(match.range) && !ups.contains { $0.overlaps(match.range) } }
      .compactMap { self.longestTrackingPrefix(of: $0.output, in: text) }
    return (ups + numbers).sorted { $0.lowerBound < $1.lowerBound }.map { String(text[$0]) }
  }

  /// 숫자 묶음 열에서 앞 묶음부터 이어 숫자 개수가 미국 송장 자릿수인 가장 긴 범위. 뒤에 다른 숫자("7489 1234 5678 12 items" 의 "12")가
  /// 띄어 붙어도 번호를 찾는다. 맞는 자릿수가 없으면 nil.
  private static func longestTrackingPrefix(of run: Substring, in text: String) -> Range<String.Index>? {
    var digitCount = 0
    var best: Range<String.Index>?
    var index = run.startIndex
    while index < run.endIndex {
      let groupEnd = run[index...].firstIndex { !$0.isASCIIDigit } ?? run.endIndex
      digitCount += run.distance(from: index, to: groupEnd)
      if self.englishTrackingDigitCounts.contains(digitCount) {
        best = run.startIndex ..< groupEnd
      }
      index = groupEnd < run.endIndex ? run.index(after: groupEnd) : groupEnd
    }
    return best
  }

  /// 줄에 은행 이름(계좌 키워드 중 "계좌"·"입금" 밖의 것)이 있는지.
  private static func hasBankName(_ text: String) -> Bool {
    let normalized = Self.normalizedForKeywords(text)
    return Self.accountKeywords.contains { normalized.contains($0) && !Self.nonBankAccountKeywords.contains($0) }
  }

  /// 한 줄에서 송장·계좌번호로 볼 수 있는 숫자 묶음. 전화번호와 범위 밖 자릿수는 뺀다.
  /// `acceptsMobileNumber`(은행 이름이 있는 계좌 줄)면 휴대폰 번호 모양(01X)을 빼지 않는다. 휴대폰 번호를 그대로 쓰는 계좌("평생계좌",
  /// "신한은행 010-1234-5678")가 흔해서다. 지역번호·안심번호, 송장 줄의 휴대폰 번호("택배 기사님 010-…"), 은행 이름 없이
  /// "입금"·"계좌"만 있는 줄의 휴대폰 번호("입금 후 010-… 로 문자 주세요")는 계속 뺀다.
  /// 국제 표기 전화번호는 "+" 바로 뒤의 묶음("+82-10-1234-5678")이거나, 앞부분이 공백·괄호를 빼고 "+82"(뒤에 "(0)" 이 붙은 것 포함)로
  /// 끝나는 묶음("+82 10-1234-5678", "(+82) 10-1234-5678", "+82 (0)10-1234-5678")이라 뺀다.
  static func numbers(in text: String, acceptsMobileNumber: Bool) -> [String] {
    self.numberGroups(in: text).compactMap { match in
      let before = text[..<match.range.lowerBound]
      let prefix = before.filter { !$0.isWhitespace && $0 != "(" && $0 != ")" }
      let isInternationalPhone = before.last == "+" || prefix.hasSuffix("+82") || prefix.hasSuffix("+820")
      let number = String(match.output)
      guard !isInternationalPhone,
            Self.numberDigitRange.contains(Self.digits(number).count),
            !Self.isPhoneNumber(number) || (acceptsMobileNumber && number.hasPrefix("01"))
      else { return nil }
      return number
    }
  }

  /// 한 줄의 숫자 묶음 중 영문자와 붙지 않은 것. 영문자와 붙은 묶음은 주문번호("A1234567890")나 이름("GS25")의 일부다.
  private static func numberGroups(in text: String) -> [Regex<Substring>.Match] {
    text.matches(of: self.numberPattern).filter { match in
      ![
        match.range.lowerBound > text.startIndex ? text[text.index(before: match.range.lowerBound)] : nil,
        match.range.upperBound < text.endIndex ? text[match.range.upperBound] : nil,
      ].contains { $0?.isASCIILetter == true }
    }
  }

  /// 0 으로 시작하는 전화번호 모양: "010-1234-5678"·"02-123-4567" 처럼 2~3·3~4·4자리 세 묶음, 또는 하이픈 없는 10~11자리.
  /// 택배·배달 화면의 안심번호(050X)는 "0504-1234-5678" 처럼 4·3~4·4자리 세 묶음, 또는 하이픈 없는 11~12자리다.
  /// 네 묶음("010-1234-5678-09", 휴대폰 번호 계좌)은 계좌로 둔다. 은행 이름이 있는 계좌 줄의 01X 휴대폰 모양은 `numbers(in:acceptsMobileNumber:)` 가 받는다.
  static func isPhoneNumber(_ number: String) -> Bool {
    guard number.hasPrefix("0") else { return false }
    let groups = number.split(separator: "-").map(\.count)
    let isSafeNumber = number.hasPrefix("050")
    switch groups.count {
    case 1:
      return isSafeNumber ? (11 ... 12).contains(groups[0]) : (10 ... 11).contains(groups[0])
    case 3:
      return (isSafeNumber ? groups[0] == 4 : (2 ... 3).contains(groups[0]))
        && (3 ... 4).contains(groups[1]) && groups[2] == 4
    default:
      return false
    }
  }

  private static func normalizedForKeywords(_ text: String) -> String {
    text.filter { !$0.isWhitespace }.lowercased()
  }

  private static func digits(_ text: String) -> String {
    text.filter(\.isASCIIDigit)
  }

  /// 같은 값이 여러 줄에 있으면(같은 송장번호를 두 번 적은 화면) 처음 것만 둔다.
  private static func unique(_ values: [CapturedText], _ key: (CapturedText) -> String) -> [CapturedText] {
    var seen: Set<String> = []
    return values.filter { seen.insert(key($0)).inserted }
  }
}

extension Character {
  var isASCIIDigit: Bool {
    self.isASCII && self.isNumber
  }

  var isASCIILetter: Bool {
    self.isASCII && self.isLetter
  }

  /// 한글 음절("가"~"힣").
  var isHangul: Bool {
    self.unicodeScalars.allSatisfy { (0xAC00 ... 0xD7A3).contains($0.value) }
  }
}
