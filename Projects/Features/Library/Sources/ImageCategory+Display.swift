import Core
import DesignSystem

/// 화면에 보이는 이름과 아이콘. Core 는 SwiftUI·문구를 갖지 않으므로 화면 쪽에 둔다.
extension ImageCategory {
  var title: String {
    switch self {
    case .gifticon: String(localized: "기프티콘", bundle: .module)
    case .receipt: String(localized: "영수증", bundle: .module)
    case .chat: String(localized: "대화 캡처", bundle: .module)
    case .shopping: String(localized: "쇼핑", bundle: .module)
    case .map: String(localized: "지도", bundle: .module)
    case .document: String(localized: "문서·메모", bundle: .module)
    case .travel: String(localized: "여행", bundle: .module)
    case .food: String(localized: "음식", bundle: .module)
    case .people: String(localized: "인물", bundle: .module)
    case .pet: String(localized: "반려동물", bundle: .module)
    case .landscape: String(localized: "풍경", bundle: .module)
    case .other: String(localized: "기타", bundle: .module)
    }
  }

  /// 카테고리 아이콘 (DesignSystem `SnapGlyph`: 컬러는 클레이 그림, 위젯 단색은 같은 모양의 벡터).
  var glyph: SnapGlyph {
    switch self {
    case .gifticon: .gift
    case .receipt: .receipt
    case .chat: .chatBubble
    case .shopping: .shoppingBag
    case .map: .mapPin
    case .document: .document
    case .travel: .suitcase
    case .food: .bowl
    case .people: .person
    case .pet: .paw
    case .landscape: .mountain
    case .other: .grid
    }
  }

  /// SF Symbols 만 받는 곳(지도 `Marker`)에 쓰는 심볼.
  var systemImage: String {
    switch self {
    case .gifticon: "gift"
    case .receipt: "receipt"
    case .chat: "bubble.left.and.bubble.right"
    case .shopping: "bag"
    case .map: "map"
    case .document: "doc.text"
    case .travel: "airplane"
    case .food: "fork.knife"
    case .people: "person.2"
    case .pet: "pawprint"
    case .landscape: "mountain.2"
    case .other: "square.grid.2x2"
    }
  }

  /// 여행은 이미지 수가 아니라 여행 수를 센다 (`LibraryModel.categoryCounts`).
  func countText(_ count: Int) -> String {
    self == .travel
      ? String(localized: "\(count)번", bundle: .module)
      : String(localized: "\(count)장", bundle: .module)
  }
}
