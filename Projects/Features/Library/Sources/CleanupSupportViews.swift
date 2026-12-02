import Core
import DesignSystem
import SwiftUI

/// 정리 화면과 최근 스크린샷 화면이 함께 쓰는 조각 (docs/ARCHITECTURE.md §4 정리 도우미).

/// 제한 접근 안내. 화면 위에 덧대지 않고 목록 첫 섹션으로 둔다.
struct CleanupLimitedSection: View {
  let selectMore: () -> Void

  var body: some View {
    Section {
      HStack {
        Label(String(localized: "선택한 사진 안에서만 정리합니다", bundle: .module), snapSymbol: .photoLimited)
          .font(.snap(.subheadline))
        Spacer()
        Button(String(localized: "사진 더 선택", bundle: .module), action: self.selectMore)
          .buttonStyle(.snapSecondary)
          .font(.snap(.subheadline))
      }
    }
  }
}

/// 삭제 결과 안내. 지운 수가 0 이면 건너뜀만 알린다.
struct CleanupNoticeSection: View {
  let notice: CleanupNotice
  let dismiss: () -> Void

  var body: some View {
    Section {
      VStack(alignment: .leading, spacing: 8) {
        if self.notice.deletedCount > 0 {
          Text(
            "\(self.notice.deletedCount)장을 지웠습니다. '최근 삭제된 항목'에 30일 동안 남고, 비우면 저장 공간이 확보됩니다.",
            bundle: .module
          )
        }
        if self.notice.skippedCount > 0 {
          Text("\(self.notice.skippedCount)장은 이미 보관함에 없어 건너뛰었습니다.", bundle: .module)
        }
        Button(String(localized: "닫기", bundle: .module), action: self.dismiss)
          .buttonStyle(.borderless)
          .foregroundStyle(.tint)
      }
      .font(.snap(.subheadline))
    }
  }
}

/// 목록 끝의 작은 안내 한 줄.
struct CleanupFootnote: View {
  let text: String

  init(_ text: String) {
    self.text = text
  }

  var body: some View {
    Text(self.text)
      .font(.snap(.footnote))
      .foregroundStyle(.secondary)
      .listRowBackground(Color.clear)
  }
}

enum CleanupText {
  /// 아래 삭제 버튼: 고른 수와 확보 용량 추정치.
  static func deleteTitle(count: Int, bytes: Int64) -> String {
    String(localized: "\(count)장 삭제 · 약 \(Self.bytes(bytes)) 확보", bundle: .module)
  }

  /// 섹션 머리말의 "모두 선택/모두 해제".
  static func bulkSelectionTitle(isAllSelected: Bool) -> String {
    if isAllSelected {
      String(localized: "모두 해제", bundle: .module)
    } else {
      String(localized: "모두 선택", bundle: .module)
    }
  }

  /// 아직 만료일을 찾지 못한 기프티콘이 있을 때의 목록 끝 안내.
  static func checkingGifticonsNote(_ count: Int) -> String {
    String(localized: "확인 중인 기프티콘 \(count)장은 만료일을 찾은 뒤 후보가 됩니다.", bundle: .module)
  }

  /// 아직 비교하지 않은 사진이 있을 때의 목록 끝 안내.
  static func uncomparedPhotosNote(_ count: Int) -> String {
    String(
      localized: """
      아직 비교하지 않은 사진 \(count)장은 비교를 마치면 비슷한 사진 묶음에 들 수 있습니다. \
      기기에 작은 버전만 있는 iCloud 사진은 비교하지 못할 수 있습니다.
      """,
      bundle: .module
    )
  }

  /// 확보 용량 추정치 문구. 파일 크기를 읽지 않고 셈한 값이다. 0 도 "Zero KB" 같은 말 대신 숫자로 보인다.
  static func bytes(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    formatter.allowsNonnumericFormatting = false
    return formatter.string(fromByteCount: bytes)
  }

  /// 비슷한 사진 한 줄의 촬영 시각: 시각만 초까지(연속 촬영을 구별한다). 날짜는 묶음 머리말(`photoGroupTimeStyle`)이 보인다.
  /// 기기 달력(`CleanupModel.calendar`)의 달력 체계·시간대로 쓴다. 로캘은 화면 환경 로캘이다.
  static func photoTimeStyle(calendar: Calendar) -> Date.FormatStyle {
    self.style(.dateTime.hour().minute().second(), calendar: calendar)
  }

  /// 비슷한 사진 묶음 머리말의 첫 장 촬영 시각: 날짜와 분까지. 달력·시간대·로캘은 `photoTimeStyle` 과 같다.
  static func photoGroupTimeStyle(calendar: Calendar) -> Date.FormatStyle {
    self.style(.dateTime.year().month().day().hour().minute(), calendar: calendar)
  }

  private static func style(_ base: Date.FormatStyle, calendar: Calendar) -> Date.FormatStyle {
    var style = base
    style.calendar = calendar
    style.timeZone = calendar.timeZone
    return style
  }

  static var sizeEstimateNote: String {
    String(
      localized: "확보 용량은 사진 크기로 셈한 추정치입니다. iCloud 사진 최적화를 쓰면 실제로 확보되는 공간이 다를 수 있습니다.",
      bundle: .module
    )
  }
}

extension CleanupSection.Kind {
  var title: String {
    switch self {
    case .expiredGifticons: String(localized: "만료된 기프티콘", bundle: .module)
    case .usedGifticons: String(localized: "사용한 기프티콘", bundle: .module)
    case .similarPhotos: String(localized: "비슷한 사진", bundle: .module)
    }
  }
}

extension View {
  /// 지우지 못했거나 보관하지 못했을 때 알림 창을 띄운다. 확인을 누르면 `dismiss` 를 부른다.
  func cleanupAlert(_ alert: CleanupAlert?, dismiss: @escaping () -> Void) -> some View {
    self.alert(
      String(localized: "정리 도우미", bundle: .module),
      isPresented: Binding(get: { alert != nil }, set: {
        if !$0 {
          dismiss()
        }
      })
    ) {
      Button(String(localized: "확인", bundle: .module)) {}
    } message: {
      Text(alert?.message ?? "")
    }
  }
}

extension CleanupAlert {
  var message: String {
    switch self {
    case .deleteNotAuthorized: String(localized: "사진을 지울 권한이 없습니다. 설정에서 사진 접근을 확인해 주세요.", bundle: .module)
    case .deleteFailed: String(localized: "사진을 지우지 못했습니다. 다시 시도해 주세요.", bundle: .module)
    case .keepFailed: String(localized: "보관하지 못했습니다. 다시 시도해 주세요.", bundle: .module)
    }
  }
}
