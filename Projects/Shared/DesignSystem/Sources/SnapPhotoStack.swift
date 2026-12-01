import SwiftUI

/// 사진 더미 클레이 그림. 앱 아이콘과 같은 모티프라 빈 화면 그림(`.empty`)과 온보딩 앱 마크(`.appMark`)에 함께 쓴다.
/// 주어진 칸에 맞춰 늘어난다(정사각형). `floatPeriod` 주기로 위아래로 천천히 떠 있고, 동작 줄이기(Reduce Motion)면 멈춘다.
/// 장식이라 VoiceOver 에서 읽지 않고 누름도 받지 않는다.
public struct SnapPhotoStack: View {
  public enum Variant: Sendable {
    /// 빈 화면: 빈 사진 두 장과 작은 반짝이.
    case empty
    /// 앱 마크: 앱 아이콘처럼 라일락 뒷장 + 로즈 테두리 앞장 + 반짝이.
    case appMark

    var illustration: SnapIllustration {
      switch self {
      case .empty: .emptyState
      case .appMark: .appMark
      }
    }
  }

  /// 떠 있기 한 주기(초).
  public nonisolated static let floatPeriod: TimeInterval = 4
  /// 기준 크기(`referenceSize`)에서 위아래로 오가는 전체 거리(pt). 그림이 커지면 같은 비율로 커진다.
  public nonisolated static let floatDistance: CGFloat = 5
  /// `floatDistance` 의 기준 그림 크기(pt).
  public nonisolated static let referenceSize: CGFloat = 120

  /// `time`(초)의 세로 이동(기준 크기에서의 pt, 아래가 +). `nil` 이면(동작 줄이기) 0 이다.
  public nonisolated static func floatOffset(at time: TimeInterval?) -> CGFloat {
    guard let time else { return 0 }
    return -CGFloat(sin(2 * Double.pi * time / self.floatPeriod)) * self.floatDistance / 2
  }

  private let variant: Variant
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  public init(_ variant: Variant = .empty) {
    self.variant = variant
  }

  public var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: self.reduceMotion)) { timeline in
      // 기준 크기 1pt 당 이동. 칸 크기에 맞춰 늘린다.
      let lift = Self.floatOffset(at: self.reduceMotion ? nil : timeline.date.timeIntervalSinceReferenceDate)
        / Self.referenceSize
      self.variant.illustration.image
        .scaledToFit()
        .visualEffect { content, proxy in
          content.offset(y: lift * min(proxy.size.width, proxy.size.height))
        }
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }
}
