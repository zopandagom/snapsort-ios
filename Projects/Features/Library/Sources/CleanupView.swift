import Core
import DesignSystem
import SwiftUI

/// 정리 화면: 만료된 기프티콘과 사용한 기프티콘, 비슷한 사진 묶음을 후보로 보이고, 고른 것을 지운다 (docs/ARCHITECTURE.md §4 정리 도우미).
/// 비슷한 사진은 묶음마다 목록 섹션 하나로 그리고, 첫 묶음 머리에 섹션 제목과 "모두 선택"을, 마지막 묶음 바닥에 섹션 바닥글을 둔다.
/// 맨 위에서 최근 스크린샷 화면(`CaptureInboxView`)으로 간다. 후보 줄은 체크 원(선택)과 나머지(사진 상세로 가는 링크)로 나뉜다:
/// 사진을 보고 고르게 하려는 것이라 체크 원이 아닌 곳을 누르면 선택이 바뀌지 않는다.
/// 체크 원을 누른 채 끌면 범위로 고르거나 풀고(`CleanupModel.dragSelectionBegan(id:)`), 목록 위·아래 끝 영역에서는 후보 줄 단위로 자동 스크롤한다.
/// 이 끌기는 셀이 아니라 List 위에 덧댄 체크 원 열 오버레이(`CleanupCheckColumnOverlay`)가 받는다: 셀에 두면 자동 스크롤로 시작 줄이
/// 화면 밖으로 나갈 때 취소된다. 손가락 위치→줄과 자동 스크롤은 `CleanupDragTracker`·`CleanupDragGeometry` 가 한다.
/// 큰 제목이 흐려지지 않게 안내는 목록 첫 섹션으로 두고, 선택 수·확보 용량을 담은 삭제 버튼은 아래 도구 막대에 둔다
/// (iOS 26 도구 막대는 글자만 있는 항목을 작은 원으로 줄여, 요약을 따로 두면 잘린다).
/// 썸네일은 `CategoryModel` 의 칸을 빌린다(`thumbnailScreenAppeared(scope: .cleanup)`).
/// 화면을 새로 열 때마다 새 방문 번호를 만들어, 지난 방문의 선택·안내가 보이지 않게 한다.
/// 후보 줄의 사진 상세는 그 섹션 안에서 넘긴다. 돌아오면 마지막으로 본 후보 줄이 보이게 한 번 스크롤한다(`CategoryModel.detailReturn`, 방문 번호로 이 화면 것인지 가른다).
public struct CleanupView: View {
  let model: CleanupModel
  let categoryModel: CategoryModel

  /// 이 화면 인스턴스의 방문 값. 사진 상세에서 돌아오면 같은 값이다(Model 의 방문과 상세의 돌아올 위치가 함께 쓴다).
  @State private var visit = UUID()
  @State private var dragTracker = CleanupDragTracker()
  @State private var checkColumn = CleanupCheckColumn()

  public init(model: CleanupModel, categoryModel: CategoryModel) {
    self.model = model
    self.categoryModel = categoryModel
  }

  public var body: some View {
    self.contentView
      .scrollEdgeEffectStyle(.hard, for: .bottom) // 아래 삭제 단추와 목록 글자가 겹쳐 읽히지 않게
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .navigationTitle(String(localized: "정리 도우미", bundle: .module))
      .snapScreenBackground()
      .toolbar {
        if self.isLoaded {
          ToolbarItemGroup(placement: .bottomBar) {
            Spacer()
            self.deleteButton
          }
        }
      }
      .cleanupAlert(self.model.alert) { self.model.alertDismissed() }
      // 끌어 선택하는 동안 줄이 하나 바뀔 때마다 가볍게 톡. 끌기가 바꾼 선택은 같은 런루프 안에서 끝나므로 이 판정 때 아직 끌기 중이다.
      .sensoryFeedback(trigger: self.model.selectedIDs) { _, _ in
        self.dragTracker.isDragging ? .selection : nil
      }
      .task { await self.model.onAppear(visit: self.visit) }
      .task { await self.categoryModel.thumbnailScreenAppeared(scope: .cleanup) }
      .onDisappear {
        // 사진 상세로 가거나 화면을 닫았다. 끌기를 끝내고, 돌아온 직후 끌기가 스크롤로 오인되지 않게 막기를 푼다.
        self.dragTracker.touchCancelled(model: self.model)
        self.checkColumn.reset()
      }
  }

  /// 이전 방문의 내용이 남아 있으면 쓰지 않고 불러오는 중으로 그린다.
  private var content: CleanupContent {
    self.model.visit == self.visit ? self.model.content : .loading
  }

  private var isLoaded: Bool {
    if case .loaded = self.content {
      true
    } else {
      false
    }
  }

  @ViewBuilder
  private var contentView: some View {
    switch self.content {
    case .loading:
      SnapLoadingDots()
    case .failed:
      // 실패해도 제한 접근 안내와 "사진 더 선택"이 첫 섹션에 남게 목록 안에 그린다.
      SnapList {
        if self.model.isLimited {
          CleanupLimitedSection {
            Task { await self.model.selectMorePhotosTapped() }
          }
        }
        Section {
          StatusMessageView(String(localized: "정리 후보를 불러오지 못했습니다", bundle: .module), symbol: .warning) {
            self.model.retryButtonTapped()
          }
          .listRowBackground(Color.clear)
        }
      }
    case let .loaded(sections):
      if self.categoryModel.thumbnailScope != .cleanup {
        // 지난 화면의 썸네일 칸이 이 화면 칸을 막지 않게, 썸네일 칸을 넘겨받은 뒤에 줄을 그린다(`GifticonListView` 와 같은 이유).
        SnapLoadingDots()
      } else {
        self.list(sections)
      }
    }
  }

  private func list(_ sections: CleanupSections) -> some View {
    ScrollViewReader { proxy in
      self.listContent(sections)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { self.dragTracker.listFrame = $0 }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { _, _ in
          self.checkColumn.offsetChanged(isOwnScroll: self.dragTracker.ownsScroll())
        }
        .overlay {
          CleanupCheckColumnOverlay(
            model: self.model,
            checkColumn: self.checkColumn,
            tracker: self.dragTracker,
            candidateIDs: sections.candidateIDs
          )
        }
        // 끌어 선택 자동 스크롤과 상세에서 돌아올 위치가 같은 reader 를 쓴다. 돌아와 다시 보일 때 이 방문의 돌아올 위치가 있으면
        // 그 후보 줄이 보이게 한 번 스크롤한다(이미 보이면 움직이지 않고, 지금 후보에 없으면 아무것도 하지 않는다).
        .onAppear {
          self.dragTracker.proxy = proxy
          guard let target = self.categoryModel.detailReturn, target.origin.visit == self.visit else { return }
          self.categoryModel.detailReturnApplied(visit: self.visit)
          proxy.scrollTo(target.id, anchor: nil)
        }
        .onChange(of: sections, initial: true) { self.dragTracker.order = sections.candidates.map(\.id) }
    }
  }

  private func listContent(_ sections: CleanupSections) -> some View {
    SnapList {
      if self.model.isLimited {
        CleanupLimitedSection {
          Task { await self.model.selectMorePhotosTapped() }
        }
      }
      if let notice = self.model.notice {
        CleanupNoticeSection(notice: notice) { self.model.noticeDismissed() }
      }
      Section {
        NavigationLink(value: CleanupRoute.captureInbox) {
          Label {
            VStack(alignment: .leading, spacing: 2) {
              Text("최근 스크린샷", bundle: .module)
              Text("30일 안에 찍은 것을 한 장씩 보관·삭제", bundle: .module)
                .font(.snap(.footnote))
                .foregroundStyle(.secondary)
            }
          } icon: {
            SnapSymbolIcon(.trayFull, size: 28)
          }
        }
      }
      if sections.isEmpty {
        Section {
          StatusMessageView(empty: String(localized: "정리할 항목이 없어요", bundle: .module))
            .listRowBackground(Color.clear)
        }
      }
      ForEach(sections.sections) { section in
        self.sectionView(section)
      }
      Section {
        if sections.checkingGifticonCount > 0 {
          CleanupFootnote(CleanupText.checkingGifticonsNote(sections.checkingGifticonCount))
        }
        if sections.uncomparedPhotoCount > 0 {
          CleanupFootnote(CleanupText.uncomparedPhotosNote(sections.uncomparedPhotoCount))
        }
        CleanupFootnote(CleanupText.sizeEstimateNote)
      }
    }
  }

  @ViewBuilder
  private func sectionView(_ section: CleanupSection) -> some View {
    switch section.kind {
    case .expiredGifticons, .usedGifticons:
      let candidates = section.candidates
      let pages = PhotoPages.pages(candidates: candidates)
      Section {
        ForEach(Array(candidates.enumerated()), id: \.element.id) { index, candidate in
          self.row(candidate, route: self.route(pages: pages, index: index))
        }
      } header: {
        self.sectionHeader(section)
      } footer: {
        if section.kind == .expiredGifticons,
           section.candidates.contains(where: { $0.gifticon?.estimatedFields.contains(.expiryDate) == true })
        {
          Text("추정한 만료일은 기본으로 고르지 않았습니다.", bundle: .module)
        }
      }
    case .similarPhotos:
      // 묶음 id 가 첫 후보 식별자와 같은 값이라 `scrollTo(후보 id)` 가 묶음 섹션을 가리키지 않게 다른 타입으로 둔다.
      ForEach(section.groups, id: \.listID) { group in
        let pages = PhotoPages.pages(candidates: group.candidates)
        Section {
          ForEach(Array(group.candidates.enumerated()), id: \.element.id) { index, candidate in
            self.row(candidate, route: self.route(pages: pages, index: index))
          }
        } header: {
          VStack(alignment: .leading, spacing: 8) {
            if group.id == section.groups.first?.id {
              self.sectionHeader(section)
            }
            Text(self.groupTitle(group))
              .textCase(nil)
          }
        } footer: {
          if group.id == section.groups.last?.id {
            Text("묶음마다 가장 큰 사진 한 장은 남김으로 두고 고르지 않았습니다.", bundle: .module)
          }
        }
      }
    }
  }
}

// MARK: - 섹션 머리말·후보 줄·삭제 버튼

extension CleanupView {
  /// 섹션 제목과 "모두 선택/모두 해제". 비슷한 사진의 "모두 선택"은 남길 장을 고르지 않는다(`bulkSelectableIDs`).
  private func sectionHeader(_ section: CleanupSection) -> some View {
    let isAllSelected = section.bulkSelectableIDs.isSubset(of: self.model.selectedIDs)
    return HStack {
      Text(section.kind.title)
      Spacer()
      Button(CleanupText.bulkSelectionTitle(isAllSelected: isAllSelected)) {
        self.model.sectionSelectionToggled(section.kind)
      }
      .buttonStyle(.borderless)
      // 루트 `snapTheme()` 의 본문 글자색이 버튼 tint 를 덮지 않게 강조색을 직접 준다.
      .foregroundStyle(.tint)
      .textCase(nil)
    }
  }

  /// 묶음 머리말: 장수와 첫 장 촬영 시각(날짜와 분까지. 초는 줄이 보인다).
  private func groupTitle(_ group: CleanupCandidateGroup) -> String {
    let count = String(localized: "\(group.candidates.count)장", bundle: .module)
    guard let date = group.candidates.first?.asset.creationDate else { return count }
    return "\(count) · \(date.formatted(CleanupText.photoGroupTimeStyle(calendar: self.model.calendar)))"
  }

  /// 상세는 누른 줄의 섹션(비슷한 사진은 묶음 하나) 안에서 넘기고, 오른쪽 위 체크로 지금 장을 고르거나 푼다(`selectsForCleanup`).
  private func route(pages: [PhotoPage], index: Int) -> PhotoDetailRoute {
    let origin = PhotoDetailOrigin(visit: self.visit, section: 0)
    return PhotoDetailRoute(pages: pages, index: index, origin: origin, selectsForCleanup: true)
  }

  private func row(_ candidate: CleanupCandidate, route: PhotoDetailRoute) -> some View {
    let isSelected = self.model.selectedIDs.contains(candidate.id)
    return HStack(spacing: 12) {
      // 터치는 위에 덧댄 체크 원 열 오버레이가 받고, 버튼 동작은 VoiceOver 등 접근성 활성화와 손 스크롤로 오버레이가 막힌 때의 탭이다.
      // 라벨을 44pt 로 넓힌 것은 오버레이의 누름 영역이기도 하다.
      Button {
        self.model.candidateToggled(id: candidate.id)
      } label: {
        SnapCheckmark(isSelected: isSelected)
          .frame(minWidth: 44, minHeight: 44)
          .contentShape(.rect)
      }
      .buttonStyle(.borderless)
      .accessibilityLabel(
        isSelected ? Text("선택 해제", bundle: .module) : Text("선택", bundle: .module)
      )
      .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
        self.checkColumn.frames[candidate.id] = $0
      }
      .onDisappear { self.checkColumn.frames[candidate.id] = nil }
      NavigationLink(value: route) {
        if let item = candidate.gifticon {
          CleanupCandidateRow(
            categoryModel: self.categoryModel,
            item: item,
            today: self.model.today,
            calendar: self.model.calendar
          )
        } else {
          CleanupSimilarPhotoRow(
            categoryModel: self.categoryModel,
            candidate: candidate,
            calendar: self.model.calendar
          )
        }
      }
      .environment(\.photoDetailOrigin, route.origin)
    }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
      self.dragTracker.rowFrameChanged(id: candidate.id, frame: $0, model: self.model)
    }
    .onDisappear { self.dragTracker.rowFrames[candidate.id] = nil }
  }

  @ViewBuilder
  private var deleteButton: some View {
    if self.model.isDeleting {
      ProgressView()
    } else {
      Button(
        CleanupText.deleteTitle(count: self.model.selectionCount, bytes: self.model.selectionBytes),
        role: .destructive
      ) {
        Task { await self.model.deleteButtonTapped() }
      }
      // 알약 버튼의 삭제와 같은 경고색 (`SnapButtonStyle`). 루트 `snapTheme()` 의 본문 글자색이 tint 를 덮어 글자색을 직접 주고,
      // 그래서 시스템이 흐리게 하지 않는 비활성 상태는 보조 글자색으로 그린다.
      .foregroundStyle(
        self.model.selectionCount == 0 ? AnyShapeStyle(SnapColor.inkSecondary) : AnyShapeStyle(SnapColor.danger)
      )
      .disabled(self.model.selectionCount == 0)
    }
  }
}

/// 후보 한 줄의 사진 쪽: 썸네일·교환처·만료일·D-n. 모델이 채운 값에는 "추정"을 붙인다.
private struct CleanupCandidateRow: View {
  let categoryModel: CategoryModel
  let item: GifticonListItem
  let today: LocalDate
  let calendar: Calendar

  var body: some View {
    HStack(spacing: 12) {
      CategoryThumbnailCell(model: self.categoryModel, asset: self.item.asset, scope: .cleanup)
        .frame(width: 56, height: 56)
        .clipShape(.rect(cornerRadius: 8))
        .photoZoomSource(self.item.asset.id, cornerRadius: 8)
      switch self.item.status {
      case .checking:
        Text("확인 중", bundle: .module)
          .foregroundStyle(.secondary)
        Spacer()
      case let .extracted(info):
        VStack(alignment: .leading, spacing: 4) {
          GifticonFieldText(
            info.redemptionPlace.map { Text($0) } ?? Text("교환처 모름", bundle: .module),
            isKnown: info.redemptionPlace != nil,
            isEstimated: self.item.estimatedFields.contains(.redemptionPlace)
          )
          .font(.snap(.body))
          GifticonFieldText(
            info.expiryDate.map { GifticonExpiryText.date($0, calendar: self.calendar) } ?? Text(
              "만료일 모름",
              bundle: .module
            ),
            isKnown: info.expiryDate != nil,
            isEstimated: self.item.estimatedFields.contains(.expiryDate)
          )
          .font(.snap(.subheadline))
          if let expiryDate = info.expiryDate {
            GifticonDueBadge(due: GifticonDue(expiryDate: expiryDate, today: self.today), isUsed: self.item.isUsed)
              .padding(.top, 2)
          }
        }
        Spacer(minLength: 0)
      }
    }
  }
}

/// 비슷한 사진 한 줄의 사진 쪽: 썸네일·촬영 시각(시각만 초까지. 날짜는 묶음 머리말이 보인다)·남길 장이면 "남김".
private struct CleanupSimilarPhotoRow: View {
  let categoryModel: CategoryModel
  let candidate: CleanupCandidate
  let calendar: Calendar

  var body: some View {
    HStack(spacing: 12) {
      CategoryThumbnailCell(model: self.categoryModel, asset: self.candidate.asset, scope: .cleanup)
        .frame(width: 56, height: 56)
        .clipShape(.rect(cornerRadius: 8))
        .photoZoomSource(self.candidate.asset.id, cornerRadius: 8)
      if let date = self.candidate.asset.creationDate {
        Text(date, format: CleanupText.photoTimeStyle(calendar: self.calendar))
          .font(.snap(.subheadline))
      }
      Spacer()
      if self.candidate.isKept {
        Text("남김", bundle: .module)
          .font(.snap(.caption, weight: .bold))
          .padding(.horizontal, 8)
          .padding(.vertical, 2)
          .background(SnapColor.neutral, in: .capsule)
          .foregroundStyle(.secondary)
      }
    }
  }
}

/// 비슷한 사진 묶음 `ForEach` 의 id. 값은 첫 후보 식별자라 다시 그리기 동작은 `CleanupCandidateGroup.id` 와 같다.
private struct CleanupGroupListID: Hashable {
  let firstID: ImageAsset.ID
}

private extension CleanupCandidateGroup {
  var listID: CleanupGroupListID {
    CleanupGroupListID(firstID: self.id)
  }
}
