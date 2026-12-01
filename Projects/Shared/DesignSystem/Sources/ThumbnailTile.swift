import ImageIO
import SwiftUI

/// 격자의 정사각형 썸네일 칸. 이미지는 칸을 채우도록 늘린 뒤 잘라 낸다.
public struct ThumbnailTile: View {
  public enum Content {
    /// 중립 면에 작은 진행 표시.
    case loading
    /// 회전하지 않은 픽셀과 바르게 보이는 방향 (Core `AnalysisImage` 의 두 값).
    case image(CGImage, orientation: CGImagePropertyOrientation)
    /// 중립 면에 클레이 아이콘. 읽지 못한 이미지의 대체 표시다.
    case placeholder(SnapSymbol)
    /// 카테고리 색 면에 카테고리 아이콘. 대표 사진이 없을 때의 대체 표시다.
    case glyph(SnapGlyph)
  }

  private let content: Content
  private let accessibilityLabel: Text

  public init(_ content: Content, accessibilityLabel: Text) {
    self.content = content
    self.accessibilityLabel = accessibilityLabel
  }

  public var body: some View {
    Rectangle()
      .fill(self.background)
      .aspectRatio(1, contentMode: .fit)
      .overlay {
        switch self.content {
        case .loading:
          ProgressView()
            .controlSize(.small)
        case let .image(cgImage, orientation):
          Image(decorative: cgImage, orientation: orientation)
            .resizable()
            .scaledToFill()
        case let .placeholder(symbol):
          Self.centered(SnapSymbolIcon(symbol))
        case let .glyph(glyph):
          Self.centered(SnapIcon(glyph))
        }
      }
      .clipped()
      // `.clipped()` 는 그리기만 자른다. 칸 밖으로 넘친 scaledToFill 이미지가 옆 칸의 터치·접근성 영역을 덮지 않게 칸 모양으로 한정한다.
      .contentShape([.interaction, .accessibility], Rectangle())
      .accessibilityElement()
      .accessibilityLabel(self.accessibilityLabel)
  }

  private var background: ColorToken {
    if case let .glyph(glyph) = self.content {
      glyph.palette.tile
    } else {
      SnapColor.neutral
    }
  }

  /// 칸 한 변의 0.4 크기로 가운데에 둔다(대표 사진 모자이크의 아이콘 칸과 같은 비율).
  private static func centered(_ icon: some View) -> some View {
    GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height) * 0.4
      icon
        .frame(width: side, height: side)
        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
    }
  }
}
