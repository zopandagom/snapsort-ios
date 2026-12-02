import Core
import Foundation

// 스토어 시나리오의 영어(미국판) 데이터. 데이터 언어가 en 일 때만 쓴다(`StoreScreenshotData.language`).
// 쿠폰 교환처·가게·상품은 미국풍 가상 이름이고(실제 브랜드 금지, docs/CONVENTIONS.md §4), 여행 지역은 실제 미국 지명,
// 좌표는 공공 명소 부근의 데모 값이다. 도형·색·D-day·기간·장 수는 한국어 데이터와 같다.
// 이 파일의 코드에는 한국어 글자를 두지 않는다(영어 스크린샷에 한글이 보이지 않게).
extension StoreScreenshotData {
  static let englishText = Copy(
    expiryText: { String(format: "Valid thru %02d/%02d/%04d", $0.month, $0.day, $0.year) },
    receiptTitle: "RECEIPT",
    receiptTotal: "TOTAL",
    receiptThanks: "Thank you!",
    receiptTotalLine: { "Total \($0)" },
    searchQuery: "Honolulu",
    stackTitle: "Kipsy",
    shoppingProducts: ["Knit Cardigan", "Canvas Tote", "Mug", "Sneakers", "Scarf", "Tumbler"],
    shoppingPrices: ["$29.00", "$18.50", "$9.90", "$54.00", "$21.00", "$15.80"],
    chatMessages: [
      (false, "Free this weekend?"), (true, "Yes, Saturday works"), (false, "Let's meet at noon"),
      (true, "Great, lunch together"), (false, "I'll send the photos later"), (true, "Thanks!"),
      (false, "Text me when you arrive"), (true, "Leaving soon"),
    ]
  )

  // MARK: - 쿠폰

  /// 한국어 표와 같은 순서의 (교환처, 상품).
  static let englishGifticonNames: [(place: String, product: String)] = [
    ("Moonhalo Coffee", "Cold Brew"),
    ("Cottoncloud Bakery", "Strawberry Shortcake"),
    ("Picnic Diner", "Chili Bowl"),
    ("Fluffy Scoops", "Ice Cream Pint"),
    ("Fernbrook Market", "$5 Gift Card"),
    ("Glimmerlight Cinema", "Movie Ticket"),
    ("Cloudshelf Books", "Book Voucher"),
    ("Breeze Burger", "Burger Combo"),
    ("Sunset Juice Co.", "Fresh Juice"),
  ]

  static let englishGifticons: [GifticonDemo] = zip(
    StoreScreenshotData.koreanGifticons,
    StoreScreenshotData.englishGifticonNames
  )
  .map { demo, name in
    GifticonDemo(
      place: name.place,
      product: name.product,
      shape: demo.shape,
      color: demo.color,
      expiryInDays: demo.expiryInDays,
      isUsed: demo.isUsed
    )
  }

  // MARK: - 여행

  /// 0번 Honolulu(바다·분화구 언덕 그림), 1번 Stowe(단풍 언덕), 2번 Santa Monica(해변). 기간은 데이터 달력(LA) 기준이고
  /// 장소 시간대로 옮겨도 날짜가 바뀌지 않는다.
  static let englishTrips: [TripDemo] = [
    TripDemo(
      key: "seongsan",
      center: Coordinate(latitude: 21.2620, longitude: -157.8060),
      start: StoreScreenshotData.date(2026, 10, 17, hour: 9),
      end: StoreScreenshotData.date(2026, 10, 19, hour: 18),
      photoCount: 12,
      placeName: "Honolulu, HI",
      timeZoneIdentifier: "Pacific/Honolulu"
    ),
    TripDemo(
      key: "gyeongju",
      center: Coordinate(latitude: 44.4654, longitude: -72.6874),
      start: StoreScreenshotData.date(2026, 9, 20, hour: 10),
      end: StoreScreenshotData.date(2026, 9, 21, hour: 17),
      photoCount: 8,
      placeName: "Stowe, VT",
      timeZoneIdentifier: "America/New_York"
    ),
    TripDemo(
      key: "gangneung",
      center: Coordinate(latitude: 34.0195, longitude: -118.4912),
      start: StoreScreenshotData.date(2026, 8, 8, hour: 11),
      end: StoreScreenshotData.date(2026, 8, 9, hour: 16),
      photoCount: 6,
      placeName: "Santa Monica, CA",
      timeZoneIdentifier: "America/Los_Angeles"
    ),
  ]

  /// 영어 데이터에서 2번 화면이 여는 여행 번호. 지도에 상호 POI 가 보이면 1(Stowe)로 바꿔 다시 찍는다.
  static let englishShownTripIndex = 0

  // MARK: - 캡처

  /// 센트 단위 금액을 미국 달러 글자로("$12.50").
  static func dollars(cents: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = Locale(identifier: "en_US")
    formatter.currencyCode = "USD"
    let value = Decimal(cents) / 100
    return formatter.string(from: value as NSDecimalNumber) ?? "$\(value)"
  }

  /// 한국어 캡처와 같은 구성: 여행 중 영수증 둘·지도·메모, 영수증 12, 메모 6, 쇼핑 8, 대화 11, 지도 4.
  static let englishCaptures: [CaptureDemo] = {
    let honolulu = StoreScreenshotData.englishTrips[0]
    let middle = honolulu.start.addingTimeInterval(honolulu.end.timeIntervalSince(honolulu.start) / 2)
    var captures: [CaptureDemo] = [
      StoreScreenshotData.receipt("Diamond Bay Poke", [("Poke Bowl", 1450), ("Iced Tea", 350)], days: 0, at: middle),
      StoreScreenshotData.receipt(
        "Trade Wind Cafe",
        [("Coconut Latte", 625)],
        days: 0,
        at: middle.addingTimeInterval(1800)
      ),
      CaptureDemo(
        category: .map,
        art: .map(0),
        lines: ["Honolulu coastal trail"],
        creationDate: middle.addingTimeInterval(3600)
      ),
      StoreScreenshotData.note(
        "Honolulu snorkel tour booking",
        ["Oct 18, 10:00 AM", "2 people", "Bring sunscreen"],
        days: 0,
        at: middle.addingTimeInterval(-3600)
      ),
    ]
    let receipts: [(String, [(String, Int)])] = [
      ("Corner Deli", [("Turkey Sandwich", 850), ("Chips", 199)]),
      ("Sunny Mart", [("Milk", 389), ("Eggs", 529), ("Apples", 649)]),
      ("Barley Bread Co.", [("Sourdough", 699), ("Croissant", 375)]),
      ("Pinewood Diner", [("Pancakes", 1095), ("Coffee", 250)]),
      ("Wildflower Cafe", [("Latte", 525)]),
      ("Sparkle Stationery", [("Notebook", 450), ("Pens", 299)]),
      ("Hilltop Bakery", [("Muffin", 325)]),
      ("Dawn Farm Stand", [("Lettuce", 249), ("Cucumbers", 199)]),
      ("Moonlight Cleaners", [("Shirt Laundry", 650)]),
      ("Alleyway Noodles", [("Chicken Noodle Soup", 1199)]),
      ("Forest Tea House", [("Chamomile Tea", 495)]),
      ("Seaside Grill", [("Seafood Platter", 3800)]),
    ]
    captures += receipts.enumerated().map { index, receipt in
      StoreScreenshotData.receipt(receipt.0, receipt.1, days: Double(index) * 6 + 2)
    }
    captures += [
      StoreScreenshotData.note(
        "Honolulu beach walk notes",
        ["Start at the trailhead", "Come back along the shore"],
        days: 3
      ),
      StoreScreenshotData.note(
        "Diamond Bay Poke, Honolulu",
        ["Loved the poke bowl", "Come back next time"],
        days: 15
      ),
      StoreScreenshotData.note("Grocery list", ["Milk", "Eggs", "Apples"], days: 1),
      StoreScreenshotData.note("Meeting notes", ["Next Tuesday", "Share the slides"], days: 8),
      StoreScreenshotData.note("Books to read", ["Two novels", "A travel memoir"], days: 22),
      StoreScreenshotData.note("Workout log", ["40-minute walk", "Stretching"], days: 30),
    ]
    captures += (0 ..< 8)
      .map { CaptureDemo(category: .shopping, art: .shopping($0), creationDate: .storeAgo($0 * 9 + 4)) }
    captures += (0 ..< 11).map { CaptureDemo(category: .chat, art: .chat($0), creationDate: .storeAgo($0 * 7 + 1)) }
    captures += (1 ..< 5).map { CaptureDemo(category: .map, art: .map($0), creationDate: .storeAgo($0 * 13 + 5)) }
    return captures
  }()
}
