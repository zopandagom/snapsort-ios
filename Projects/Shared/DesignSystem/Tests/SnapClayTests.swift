import Testing
import UIKit
@testable import DesignSystem

struct SnapClayTests {
  /// 코드가 부르는 모든 클레이 에셋 이름.
  private static let assetNames: [String] = SnapSymbol.allCases.map(\.assetName)
    + SnapGlyph.allCases.map(\.clayAssetName)
    + SnapIllustration.allCases.map(\.rawValue)
    + [true, false].map(SnapCheckmark.assetName(isSelected:))
    + SnapToolbarIcon.allCases.map(\.assetName)

  @Test("코드가 부르는 클레이 에셋이 리소스 번들에 있고 원래 색으로 그린다", arguments: SnapClayTests.assetNames)
  func assetExists(name: String) throws {
    let image = try #require(UIImage(named: name, in: .module, with: nil), "에셋 없음: \(name)")
    #expect(image.renderingMode == .alwaysOriginal)
    // 정사각형 그림이라 칸에 맞출 때 어긋나지 않는다.
    #expect(image.size.width == image.size.height)
  }

  @Test("툴바 아이콘은 26pt 고정 크기다(늘어나지 않아야 툴바가 둥근 아이콘 버튼으로 그린다)", arguments: SnapToolbarIcon.allCases)
  func toolbarIconSize(icon: SnapToolbarIcon) throws {
    let image = try #require(UIImage(named: icon.assetName, in: .module, with: nil))
    #expect(image.size == CGSize(width: 26, height: 26))
  }

  @Test("클레이 에셋 이름이 겹치지 않는다")
  func uniqueNames() {
    #expect(Set(Self.assetNames).count == Self.assetNames.count)
  }
}
