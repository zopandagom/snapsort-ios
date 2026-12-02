import CoreGraphics
import Testing
@testable import Core

/// 영어 화면의 키워드·말풍선 시각 규칙. OCR 줄은 지어낸 텍스트다(브랜드는 가상 이름, 번호는 지어낸 값).
struct RuleClassifierEnglishTests {
  @Test(
    "영어 키워드가 기준 개수 이상이면 정보형 카테고리로 정한다",
    arguments: [
      (["Kipsy Coffee", "eGift Card", "Redeem at Kipsy Coffee", "Expires 12/31/2026"], ImageCategory.gifticon),
      (["Gift Card", "Voucher #0000"], .gifticon),
      (["Kipsy Coffee Gift Card", "0000 0000 0000 0000", "$25.00"], .gifticon),
      (["Linen Shirt", "$39.00", "Select Size", "Add to Cart"], .shopping),
      (["Your Cart (2)", "Free Shipping on orders over $50", "Checkout"], .shopping),
      (["Your location", "Union Square", "Directions", "Transit 24 min"], .map),
      (["Search Maps", "Add Stop", "Avoid Tolls"], .map),
      (["Mina", "See you at 7!", "Text Message"], .chat),
      (["Jordan", "Type a message"], .chat),
    ]
  )
  func classifiesEnglishKeywords(texts: [String], expected: ImageCategory) {
    let categories = RuleClassifier.classify(asset: screenshot, labels: [], textLines: texts.map(line))

    #expect(categories == [expected])
  }

  @Test(
    "영문 키워드는 낱말 중간에서 찾지 않는다",
    arguments: [
      ["bitmap editor", "transition effects"],
      ["Mapping tools", "redirections"],
      ["Expiresoon", "Giftcardshop"],
      ["지도checkout", "결제checkout"],
    ]
  )
  func ignoresEnglishKeywordInsideWord(texts: [String]) {
    let categories = RuleClassifier.classify(asset: screenshot, labels: [], textLines: texts.map(line))

    #expect(categories == [.other])
  }

  @Test("영문 키워드 끝의 복수형 s 는 같은 낱말로 본다")
  func acceptsPluralEnglishKeyword() {
    let categories = RuleClassifier.classify(
      asset: screenshot,
      labels: [],
      textLines: [line("Gift Cards"), line("Expires 12/31/2026")]
    )

    #expect(categories == [.gifticon])
  }

  @Test("영문 키워드는 문장 부호와 붙어도 낱말 경계로 본다")
  func acceptsEnglishKeywordNextToPunctuation() {
    let categories = RuleClassifier.classify(
      asset: screenshot,
      labels: [],
      textLines: [line("(Directions)"), line("Transit:")]
    )

    #expect(categories == [.map])
  }

  @Test(
    "영어 키워드 하나뿐인 화면은 정하지 않는다",
    arguments: [
      ["Hotel Kipsy", "Check-in Dec 3", "Checkout Dec 5"],
      ["Your free trial expires in 3 days", "Manage subscription"],
      ["Redeem Gift Card or Code", "Enter code"],
      ["Recipe", "Directions", "Preheat the oven to 350°F."],
    ]
  )
  func ignoresSingleEnglishKeyword(texts: [String]) {
    let categories = RuleClassifier.classify(asset: screenshot, labels: [], textLines: texts.map(line))

    #expect(categories == [.other])
  }

  @Test("한국 쇼핑몰 화면의 영문 버튼은 한국어 키워드와 함께 쇼핑이다")
  func countsEnglishButtonOnKoreanShoppingScreen() {
    let categories = RuleClassifier.classify(
      asset: screenshot,
      labels: [],
      textLines: [line("린넨 셔츠"), line("무료배송"), line("CHECKOUT")]
    )

    #expect(categories == [.shopping])
  }

  @Test("영어 말풍선 시각이 세 줄 이상이고 오름차순이면 대화 캡처다")
  func classifiesEnglishChatTimestamps() {
    let texts = ["Jordan", "Are we still on?", "9:58 AM", "Yes, see you at noon", "10:02 AM", "Great", "10:03 a.m."]

    let categories = RuleClassifier.classify(asset: screenshot, labels: [], textLines: texts.map(line))

    #expect(categories == [.chat])
  }

  @Test("영어 말풍선 시각은 자정을 넘겨도 오름차순으로 센다")
  func countsEnglishTimestampsAcrossMidnight() {
    let texts = ["11:48 PM", "11:59 PM", "12:04 AM"]

    let categories = RuleClassifier.classify(asset: screenshot, labels: [], textLines: texts.map(line))

    #expect(categories == [.chat])
  }

  @Test(
    "탑승권·예약 확인의 영어 시각은 대화로 보지 않는다",
    arguments: [
      // 탑승권: 한 줄 시각 두 줄(탑승·출발)은 영어 기준 줄 수에 못 미친다.
      ["Boarding Pass", "SFO → JFK", "Boarding", "9:50 AM", "Departs", "10:30 AM"],
      // 예약 확인: 입실·퇴실·체크인 시각이 줄어드는 쌍이 많다.
      ["Reservation", "Check-in", "3:00 PM", "Check-out", "11:00 AM", "Breakfast", "7:00 AM"],
      // 문장 속 시각과 상태 막대 시각은 줄 전체가 아니거나 AM·PM 이 없다.
      ["9:41", "Meeting at 3:00 PM", "Lunch at 12:30 PM", "Call at 5:15 PM"],
    ]
  )
  func ignoresNonChatEnglishTimestamps(texts: [String]) {
    let categories = RuleClassifier.classify(asset: screenshot, labels: [], textLines: texts.map(line))

    #expect(categories == [.other])
  }

  @Test("한국어 말풍선 시각 기준(두 줄)은 그대로다")
  func keepsKoreanChatTimestampMinimum() {
    let categories = RuleClassifier.classify(
      asset: screenshot,
      labels: [],
      textLines: [line("오후 3:12"), line("오후 3:15")]
    )

    #expect(categories == [.chat])
  }
}

private let screenshot = ImageAsset(
  id: "screenshot",
  creationDate: nil,
  coordinate: nil,
  pixelWidth: 1170,
  pixelHeight: 2532,
  isScreenshot: true
)

private func line(_ text: String) -> RecognizedTextLine {
  RecognizedTextLine(text: text, confidence: 0.9, boundingBox: .zero)
}
