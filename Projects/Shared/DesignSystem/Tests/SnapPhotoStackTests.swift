import DesignSystem
import Foundation
import Testing

struct SnapPhotoStackTests {
  @Test("시간이 없으면(동작 줄이기) 움직이지 않는다")
  func restsWithoutTime() {
    #expect(SnapPhotoStack.floatOffset(at: nil) == 0)
  }

  @Test("기준 크기에서 위아래 5pt 안에서 뜬다", arguments: stride(from: 0.0, to: 8.0, by: 0.37).map(\.self))
  func floatsWithinDistance(time: Double) {
    #expect(abs(SnapPhotoStack.floatOffset(at: time)) <= SnapPhotoStack.floatDistance / 2 + 0.0001)
  }

  @Test("한 주기 4초 동안 위아래 끝까지 오간다")
  func period() {
    #expect(SnapPhotoStack.floatPeriod == 4)
    let start = SnapPhotoStack.floatOffset(at: 1)
    let later = SnapPhotoStack.floatOffset(at: 1 + SnapPhotoStack.floatPeriod * 11)
    #expect(abs(start - later) < 0.0001)
    #expect(abs(SnapPhotoStack.floatOffset(at: 1) + SnapPhotoStack.floatDistance / 2) < 0.0001)
    #expect(abs(SnapPhotoStack.floatOffset(at: 3) - SnapPhotoStack.floatDistance / 2) < 0.0001)
  }
}
