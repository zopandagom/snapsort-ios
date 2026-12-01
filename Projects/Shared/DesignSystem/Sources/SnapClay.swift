import SwiftUI

/// 클레이 그림 에셋(`Resources/Clay.xcassets`). 1024px 원본을 아이콘은 384px, 일러스트는 512px, 툴바 아이콘은 26pt(@2x·@3x)로 줄여 넣었다.
/// 에셋은 원래 색으로 그린다(`template-rendering-intent: original`, 코드에서도 `.renderingMode(.original)`). 버튼·목록·툴바 안에서도
/// tint 로 칠해지지 않는다. iOS 가 단색으로 바꿔 그리는 자리(목록 줄 밀기 단추·메뉴 항목)와 작은 조작 표시(chevron·링크 화살표·
/// 지도 위치 단추), SF Symbols 만 받는 곳(지도 `Marker`)은 계속 SF Symbols 를 쓴다(CONVENTIONS §1).
/// 장식이라 이름을 VoiceOver 에서 읽지 않는다(`Image(decorative:)`).
enum SnapClay {
  /// 칸에 맞춰 늘어나는 클레이 그림. 정사각형 그림이라 `.scaledToFit()` 과 함께 쓴다.
  static func image(_ assetName: String) -> Image {
    Image(decorative: assetName, bundle: .module)
      .renderingMode(.original)
      .resizable()
  }
}

/// 클레이 일러스트. 디자인 시스템 안의 그림(`SnapPhotoStack`·`SnapProgressArt`)만 쓴다.
enum SnapIllustration: String, CaseIterable {
  /// 앱 아이콘과 같은 사진 더미(온보딩 앱 마크).
  case appMark = "clay_app_mark"
  /// 빈 사진 두 장(보일 것이 없는 빈 화면).
  case emptyState = "clay_empty_state"
  /// 사진 한 장(분류 진행 그림의 떨어지는 카드).
  case photoCard = "clay_photo_card"
  /// 글줄 위 돋보기(글자 읽기 진행 그림).
  case readingDocument = "clay_reading_document"

  var image: Image {
    SnapClay.image(self.rawValue)
  }
}

/// 상태 안내·정보 줄·버튼·온보딩의 클레이 아이콘. 대신한 SF Symbol 이름을 case 설명에 적는다.
public enum SnapSymbol: String, CaseIterable, Sendable {
  /// `exclamationmark.triangle`: 불러오기·읽기 실패.
  case warning
  /// `icloud`: iCloud 원본 대신 기기의 작은 버전.
  case icloud
  /// `icloud.slash`: iCloud 에만 있거나 읽을 수 없는 사진.
  case icloudSlash = "icloud_slash"
  /// `photo.badge.exclamationmark`: 보관함에 없는 사진.
  case photoMissing = "photo_missing"
  /// `photo.badge.checkmark`: 선택한 사진만(제한 접근).
  case photoLimited = "photo_limited"
  /// `house`: 홈으로 나가도 계속.
  case house
  /// `tray.full`: 최근 스크린샷.
  case trayFull = "tray_full"
  /// `sparkles`: 정리 도우미.
  case sparkles
  /// `checkmark.circle.fill`: 분류 완료.
  case done
  /// `magnifyingglass`: 검색.
  case search
  /// `map`: 주소.
  case map
  /// `shippingbox`: 운송장 번호.
  case parcel
  /// `banknote`: 계좌 번호.
  case banknote
  /// `barcode.viewfinder`: 바코드.
  case barcode
  /// `doc.on.doc`: 복사함.
  case copied
  /// `lock`·`lock.slash`: 사진 접근 거부·제한.
  case lock
  /// `lock.shield`: 개인정보 약속.
  case lockShield = "lock_shield"
  /// `bell`: 만료 알림 받기.
  case bell
  /// `bell.slash`: 만료 알림 꺼짐.
  case bellSlash = "bell_slash"
  /// `bell.badge`: 만료 전 알림(온보딩).
  case bellBadge = "bell_badge"
  /// `tray.and.arrow.down`: 보관(최근 스크린샷).
  case keep
  /// `trash`: 삭제 표시(최근 스크린샷).
  case trash

  var assetName: String {
    "clay_symbol_\(self.rawValue)"
  }

  /// 칸에 맞춰 늘어나는 그림. `.scaledToFit()` 과 함께 쓴다.
  public var image: Image {
    SnapClay.image(self.assetName)
  }
}

public extension SnapGlyph {
  /// 카테고리의 클레이 그림. 칸에 맞춰 늘어난다. 보통은 `SnapIcon`·`IconTile` 로 쓴다.
  var clayImage: Image {
    SnapClay.image(self.clayAssetName)
  }

  internal var clayAssetName: String {
    "clay_glyph_\(self.rawValue)"
  }
}

/// 고르기 체크 원(클레이 그림). 켜짐은 로즈 원에 체크, 꺼짐은 빈 원이다. `size`(pt)에서 시작해 `textStyle` 을 따라
/// 큰 글씨에서 커진다. 선택 상태는 부르는 쪽 버튼의 접근성 라벨·특성이 말하므로 그림은 VoiceOver 에서 읽지 않는다.
public struct SnapCheckmark: View {
  private let isSelected: Bool
  @ScaledMetric private var size: CGFloat

  public init(isSelected: Bool, size: CGFloat = 26, relativeTo textStyle: Font.TextStyle = .title3) {
    self.isSelected = isSelected
    self._size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
  }

  /// 켜짐·꺼짐 에셋 이름.
  nonisolated static func assetName(isSelected: Bool) -> String {
    isSelected ? "clay_control_check_on" : "clay_control_check_off"
  }

  public var body: some View {
    SnapClay.image(Self.assetName(isSelected: self.isSelected))
      .scaledToFit()
      .frame(width: self.size, height: self.size)
      .modifier(SnapClayDisabled())
      .accessibilityHidden(true)
  }
}

/// 툴바 버튼의 클레이 아이콘. 툴바는 라벨이 고유 크기를 가진 이미지일 때만 둥근 아이콘 버튼으로 그리고, 늘어나는 그림(`resizable`)은
/// 일반 뷰로 다뤄 막대 전체로 펼친다. 그래서 툴바용은 26pt 고정 크기 에셋(@2x·@3x)을 늘리지 않고 그대로 쓴다.
public enum SnapToolbarIcon: String, CaseIterable, Sendable {
  /// `arrow.up.arrow.down`: 정렬.
  case sort
  /// `rectangle.3.group`: 묶기.
  case group
  /// `checkmark.circle.fill`: 고른 체크 원(사진 상세의 정리 고르기).
  case checkOn = "check_on"
  /// `circle`: 고르지 않은 체크 원.
  case checkOff = "check_off"

  var assetName: String {
    "clay_toolbar_\(self.rawValue)"
  }

  /// 26pt 고정 크기 그림. 툴바 `Label` 의 아이콘으로 쓴다(`Label(_:toolbarIcon:)`).
  public var image: Image {
    Image(decorative: self.assetName, bundle: .module)
      .renderingMode(.original)
  }
}

public extension Label where Title == Text, Icon == Image {
  /// 툴바 버튼 라벨. 툴바는 아이콘만 보이고, 글자는 VoiceOver 가 읽는다.
  init(_ titleKey: LocalizedStringKey, toolbarIcon: SnapToolbarIcon) {
    self.init {
      Text(titleKey)
    } icon: {
      toolbarIcon.image
    }
  }
}

/// 클레이 아이콘을 단 `Label`. 아이콘은 `size`(pt)에서 시작해 `textStyle` 을 따라 큰 글씨에서 커진다.
/// 아이콘은 원래 색으로 그려 `.foregroundStyle` 이 글자에만 적용된다. 감싼 뷰가 아니라 `Label` 그대로라
/// 툴바·버튼의 라벨 스타일(툴바의 아이콘만 보이기 등)을 시스템 아이콘 Label 과 똑같이 받는다.
public extension Label where Title == Text, Icon == SnapSymbolIcon {
  init(
    _ titleKey: LocalizedStringKey,
    snapSymbol: SnapSymbol,
    size: CGFloat = 22,
    relativeTo textStyle: Font.TextStyle = .subheadline
  ) {
    self.init {
      Text(titleKey)
    } icon: {
      SnapSymbolIcon(snapSymbol, size: size, relativeTo: textStyle)
    }
  }

  init(
    _ title: some StringProtocol,
    snapSymbol: SnapSymbol,
    size: CGFloat = 22,
    relativeTo textStyle: Font.TextStyle = .subheadline
  ) {
    self.init {
      Text(title)
    } icon: {
      SnapSymbolIcon(snapSymbol, size: size, relativeTo: textStyle)
    }
  }
}

/// 클레이 아이콘 하나. 장식이라 VoiceOver 에서 읽지 않는다. 비활성 버튼 안에서는 흐리게 그린다(`SnapClayDisabled`).
public struct SnapSymbolIcon: View {
  private let symbol: SnapSymbol
  private let isScaled: Bool
  @ScaledMetric private var size: CGFloat

  /// 칸에 맞춰 늘어난다(정사각형). 크기는 부르는 쪽이 `frame` 으로 정한다.
  public init(_ symbol: SnapSymbol) {
    self.symbol = symbol
    self.isScaled = false
    self._size = ScaledMetric(wrappedValue: 0)
  }

  /// `size`(pt)에서 시작해 `textStyle` 을 따라 큰 글씨에서 커진다.
  public init(_ symbol: SnapSymbol, size: CGFloat, relativeTo textStyle: Font.TextStyle = .body) {
    self.symbol = symbol
    self.isScaled = true
    self._size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
  }

  public var body: some View {
    if self.isScaled {
      self.image
        .frame(width: self.size, height: self.size)
    } else {
      self.image
    }
  }

  private var image: some View {
    self.symbol.image
      .scaledToFit()
      .modifier(SnapClayDisabled())
      .accessibilityHidden(true)
  }
}

/// 비활성(`isEnabled` 거짓)이면 클레이 그림의 채도를 빼고 흐리게 한다. 원래 색으로 그려 버튼 스타일의 비활성 글자색을 받지 않기 때문이다.
struct SnapClayDisabled: ViewModifier {
  static let disabledOpacity = 0.45

  @Environment(\.isEnabled) private var isEnabled

  func body(content: Content) -> some View {
    content
      .saturation(self.isEnabled ? 1 : 0)
      .opacity(self.isEnabled ? 1 : Self.disabledOpacity)
  }
}
