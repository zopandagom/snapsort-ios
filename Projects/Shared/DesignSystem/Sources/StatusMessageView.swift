import SwiftUI

/// 빈 화면·불러오기 실패 안내. `ContentUnavailableView` 에 선택적 다시 시도 버튼을 붙인다.
/// 상태 아이콘(오류·사진 상태 안내)은 클레이 아이콘(`SnapSymbol`), 보일 것이 없는 '없음' 빈 화면은 사진 더미 그림(`SnapPhotoStack`),
/// 카테고리를 가리키는 안내는 카테고리 아이콘(`SnapGlyph`)을 쓴다.
public struct StatusMessageView: View {
  private enum Icon {
    case symbol(SnapSymbol)
    case glyph(SnapGlyph)
    case photoStack
  }

  private let title: String
  private let icon: Icon
  private let description: String?
  private let retry: (() -> Void)?

  /// - Parameter retry: 정하면 "다시 시도" 버튼을 보이고 누를 때 부른다.
  public init(_ title: String, symbol: SnapSymbol, description: String? = nil, retry: (() -> Void)? = nil) {
    self.title = title
    self.icon = .symbol(symbol)
    self.description = description
    self.retry = retry
  }

  /// 카테고리를 가리키는 안내(예: 여행을 찾을 수 없음). 아이콘을 색 칸에 그린다.
  public init(_ title: String, glyph: SnapGlyph, description: String? = nil, retry: (() -> Void)? = nil) {
    self.title = title
    self.icon = .glyph(glyph)
    self.description = description
    self.retry = retry
  }

  /// 보일 것이 없는 '없음' 빈 화면. 제목 위에 사진 더미 그림을 그린다(떠 있기는 동작 줄이기면 멈춘다).
  public init(empty title: String, description: String? = nil) {
    self.title = title
    self.icon = .photoStack
    self.description = description
    self.retry = nil
  }

  public var body: some View {
    ContentUnavailableView {
      // 제목이 상태를 말하므로 아이콘은 VoiceOver 에서 읽지 않는다.
      Label {
        Text(self.title)
      } icon: {
        switch self.icon {
        case let .symbol(symbol):
          SymbolHeaderIcon(symbol: symbol)
        case let .glyph(glyph):
          GlyphHeaderIcon(glyph: glyph)
        case .photoStack:
          PhotoStackHeaderIcon()
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(self.title))
    } description: {
      if let description = self.description {
        Text(description)
      }
    } actions: {
      if let retry = self.retry {
        Button(String(localized: "다시 시도", bundle: .module), action: retry)
          .buttonStyle(.snapSecondary)
      }
    }
  }
}

/// 안내 제목 위의 클레이 아이콘. 큰 글씨를 따라 커지되 화면을 덮지 않게 `maxSize` 에서 멈춘다.
private struct SymbolHeaderIcon: View {
  static let maxSize: CGFloat = 140

  let symbol: SnapSymbol

  @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 80

  var body: some View {
    SnapSymbolIcon(self.symbol)
      .frame(width: min(self.size, Self.maxSize), height: min(self.size, Self.maxSize))
  }
}

/// 빈 화면 제목 위의 카테고리 아이콘. 큰 글씨를 따라 커진다.
private struct GlyphHeaderIcon: View {
  let glyph: SnapGlyph

  @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 64

  var body: some View {
    IconTile(self.glyph, size: self.size)
  }
}

/// 빈 화면 제목 위의 사진 더미 그림. 큰 글씨를 따라 커지되 화면을 덮지 않게 `maxSize` 에서 멈춘다.
private struct PhotoStackHeaderIcon: View {
  static let maxSize: CGFloat = 180

  @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 120

  var body: some View {
    SnapPhotoStack(.empty)
      .frame(width: min(self.size, Self.maxSize), height: min(self.size, Self.maxSize))
  }
}
