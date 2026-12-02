import Core
import DesignSystem
import SwiftUI

/// 사진 상세 아래의 캡처 행동 (docs/ARCHITECTURE.md §4 캡처 정보 추출). 페이저 밖에 하나만 두고 지금 장(`assetID`) 기준으로 그린다.
/// 기프티콘 목록·정리 화면의 기프티콘 후보·보관함 곧 만료 띠에서 연 장이면 교환처·만료일·D-n·사용함 버튼·바코드 상태를, 저장된 OCR 줄에서 찾은 주소마다 "지도에서 보기",
/// 송장·계좌번호마다 "복사"를 보인다. 바코드 크게 보기 화면과 복사 안내의 표시 여부는 화면 일시 상태라 이 View 가 갖고,
/// `PhotoDetailView` 가 `.id` 로 장마다 새로 만들어 지난 장의 표시가 이어지지 않는다.
struct CaptureActionsPanel: View {
  let model: CaptureActionsModel
  let assetID: ImageAsset.ID

  @State private var isShowingBarcode = false
  @State private var isShowingCopied = false

  var body: some View {
    // 다른 사진의 상태가 남아 있으면 그리지 않는다.
    if self.model.detailID == self.assetID {
      self.panel
    }
  }

  private var panel: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let gifticon = self.model.gifticon {
        self.gifticonSection(gifticon)
      }
      if case let .loaded(info) = self.model.captureInfo {
        self.captureSection(info)
      }
    }
    .padding()
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(SnapColor.card)
    .overlay(alignment: .top) {
      if self.isShowingCopied {
        Label(String(localized: "복사했습니다", bundle: .module), snapSymbol: .copied)
          .font(.snap(.subheadline))
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
          .background(SnapColor.card, in: .capsule)
          .offset(y: -48)
          .transition(.opacity)
      }
    }
    // 사용 여부를 저장했을 때(`usageRevision` 은 쓰기에 성공했을 때만 오른다)와 복사했을 때 햅틱을 준다.
    .sensoryFeedback(.success, trigger: self.model.usageRevision)
    .sensoryFeedback(trigger: self.model.copied) { _, copied in
      copied == nil ? nil : .selection
    }
    // 복사할 때마다 잠깐 보인다. 다시 복사하면 처음부터 센다.
    .task(id: self.model.copied) {
      guard self.model.copied != nil else { return }
      withAnimation { self.isShowingCopied = true }
      try? await Task.sleep(for: .seconds(1.5))
      guard !Task.isCancelled else { return }
      withAnimation { self.isShowingCopied = false }
    }
    .alert(
      self.model.alert?.title ?? "",
      isPresented: Binding(
        get: { self.model.alert != nil },
        set: { isPresented in
          if !isPresented {
            self.model.alertDismissed()
          }
        }
      ),
      presenting: self.model.alert
    ) { _ in
      Button(String(localized: "확인", bundle: .module), role: .cancel) {}
    } message: { alert in
      Text(alert.message)
    }
    .fullScreenCover(isPresented: self.$isShowingBarcode) {
      BarcodeFullScreenView(barcode: self.model.barcode) {
        self.isShowingBarcode = false
      }
    }
  }

  // MARK: - 기프티콘

  @ViewBuilder
  private func gifticonSection(_ gifticon: GifticonListItem) -> some View {
    if case let .extracted(info) = gifticon.status {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 4) {
          GifticonFieldText(
            info.redemptionPlace.map { Text($0) } ?? Text("교환처 모름", bundle: .module),
            isKnown: info.redemptionPlace != nil,
            isEstimated: gifticon.estimatedFields.contains(.redemptionPlace)
          )
          .font(.snap(.headline, weight: .bold))
          GifticonFieldText(
            info.expiryDate.map { GifticonExpiryText.date($0, calendar: self.model.calendar) } ?? Text(
              "만료일 모름",
              bundle: .module
            ),
            isKnown: info.expiryDate != nil,
            isEstimated: gifticon.estimatedFields.contains(.expiryDate)
          )
          .font(.snap(.subheadline))
        }
        Spacer()
        if let expiryDate = info.expiryDate {
          GifticonDueBadge(due: GifticonDue(expiryDate: expiryDate, today: self.model.today), isUsed: gifticon.isUsed)
        }
      }
    } else {
      Text("만료일을 확인하는 중입니다", bundle: .module)
        .font(.snap(.subheadline))
        .foregroundStyle(.secondary)
    }
    HStack {
      self.barcodeView
      Spacer()
      Button(
        gifticon.isUsed
          ? String(localized: "미사용으로 되돌리기", bundle: .module)
          : String(localized: "사용함으로 표시", bundle: .module)
      ) {
        Task { await self.model.usedButtonTapped() }
      }
      .buttonStyle(.snapSecondary)
      .disabled(self.model.isUpdatingUsage)
    }
  }

  @ViewBuilder
  private var barcodeView: some View {
    switch self.model.barcode {
    case .notApplicable, .waitingForImage:
      // 이미지를 읽는 동안은 이미지 자리의 진행 표시만 보인다.
      EmptyView()
    case .detecting:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("바코드 찾는 중", bundle: .module)
      }
      .font(.snap(.subheadline))
      .foregroundStyle(.secondary)
    case .found:
      Button {
        self.isShowingBarcode = true
      } label: {
        Label(String(localized: "바코드 크게 보기", bundle: .module), snapSymbol: .barcode)
      }
      .buttonStyle(.snapPrimary)
    case let .notFound(isLocalFallback):
      VStack(alignment: .leading, spacing: 2) {
        Text("바코드를 찾지 못했습니다", bundle: .module)
        if isLocalFallback {
          Text("작은 버전이라 찾지 못했을 수 있습니다", bundle: .module)
            .font(.snap(.caption))
        }
      }
      .font(.snap(.subheadline))
      .foregroundStyle(.secondary)
    case .failed:
      Label(String(localized: "바코드를 읽지 못했습니다", bundle: .module), snapSymbol: .warning)
        .font(.snap(.subheadline))
        .foregroundStyle(.secondary)
    case .imageUnavailable:
      Text("사진을 볼 수 없어 바코드를 찾을 수 없습니다", bundle: .module)
        .font(.snap(.subheadline))
        .foregroundStyle(.secondary)
    }
  }

  // MARK: - 주소·번호

  @ViewBuilder
  private func captureSection(_ info: CaptureInfo) -> some View {
    ForEach(info.addresses, id: \.self) { address in
      self.actionRow(address.text, symbol: .map, buttonTitle: String(localized: "지도에서 보기", bundle: .module)) {
        Task { await self.model.addressTapped(address) }
      }
    }
    ForEach(info.trackingNumbers, id: \.self) { number in
      self.actionRow(number.text, symbol: .parcel, buttonTitle: String(localized: "복사", bundle: .module)) {
        Task { await self.model.numberCopyTapped(number) }
      }
    }
    ForEach(info.accountNumbers, id: \.self) { number in
      self.actionRow(number.text, symbol: .banknote, buttonTitle: String(localized: "복사", bundle: .module)) {
        Task { await self.model.numberCopyTapped(number) }
      }
    }
  }

  private func actionRow(
    _ text: String,
    symbol: SnapSymbol,
    buttonTitle: String,
    action: @escaping () -> Void
  ) -> some View {
    HStack {
      Label(text, snapSymbol: symbol)
        .font(.snap(.subheadline))
        .lineLimit(2)
      Spacer()
      Button(buttonTitle, action: action)
        .buttonStyle(.snapSecondary)
        .font(.snap(.subheadline))
    }
  }
}

extension CaptureActionAlert {
  var title: String {
    switch self {
    case .usageUpdateFailed: String(localized: "사용 여부를 저장하지 못했습니다", bundle: .module)
    case .mapsUnavailable: String(localized: "지도 앱을 열지 못했습니다", bundle: .module)
    }
  }

  var message: String {
    switch self {
    case .usageUpdateFailed: String(localized: "잠시 뒤 다시 시도해 주세요.", bundle: .module)
    case .mapsUnavailable: String(localized: "지도 앱이 설치되어 있는지 확인해 주세요.", bundle: .module)
    }
  }
}
