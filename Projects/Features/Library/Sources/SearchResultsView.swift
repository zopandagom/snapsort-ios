import Core
import DesignSystem
import SwiftUI

/// 보관함 검색 결과 (docs/ARCHITECTURE.md §4 검색). 보관함 화면의 NavigationStack 루트 내용으로, 검색 중에는 카테고리 카드 대신 보인다.
/// 위에서부터 이름이 맞은 카테고리 줄(카테고리 화면·각 목록으로), 캐시된 장소 이름이 맞은 여행 줄(여행 폴더 상세로),
/// 사진 줄(최신순, 맞은 곳 한 줄. 주소·번호 행동만 있는 사진 상세로, 상세는 사진 줄 안에서 넘긴다)이다.
/// 상세에서 돌아오면 마지막으로 본 사진 줄이 보이게 한 번 스크롤한다(`CategoryModel.detailReturn`).
/// 썸네일은 카테고리 화면과 같은 보관 규칙을 쓰도록 `CategoryModel` 의 칸을 빌린다(`thumbnailScreenAppeared(scope: .search)`).
/// 검색어와 맞은 줄(OCR 텍스트)은 화면에만 보이고 로그에 남기지 않는다 (docs/CONVENTIONS.md §4).
struct SearchResultsView: View {
  let model: SearchModel
  let categoryModel: CategoryModel
  let isLimited: Bool
  /// 카테고리 줄을 카테고리 화면 줌 전환의 출발점으로 삼는 이름 공간(`LibraryView.zoomNamespace`).
  /// 검색 중에는 카테고리 카드가 없으므로 같은 카테고리 id 가 겹치지 않는다.
  let zoomNamespace: Namespace.ID

  /// 이 화면 인스턴스의 방문 값. 사진 상세에서 돌아오면 같은 값이라 돌아올 위치가 이 화면 것인지 가른다.
  @State private var visit = UUID()

  init(model: SearchModel, categoryModel: CategoryModel, isLimited: Bool, zoomNamespace: Namespace.ID) {
    self.model = model
    self.categoryModel = categoryModel
    self.isLimited = isLimited
    self.zoomNamespace = zoomNamespace
  }

  var body: some View {
    self.contentView
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      // 분기마다가 아니라 바깥 하나에 둬, 분기가 바뀔 때 다시 읽기 루프와 썸네일 범위가 끊겼다 다시 시작하지 않게 한다.
      .task { await self.model.onAppear() }
      .task { await self.categoryModel.thumbnailScreenAppeared(scope: .search) }
  }

  @ViewBuilder
  private var contentView: some View {
    if self.model.loadState == .unavailable {
      StatusMessageView(
        String(localized: "검색할 수 없습니다", bundle: .module),
        symbol: .search,
        description: String(localized: "분류 결과를 열지 못했습니다.", bundle: .module)
      )
    } else if self.model.loadState == .failed {
      // 검색어가 없어도 실패 화면이다. 안내만 보이면 입력해도 결과가 안 나오는 이유를 모른다.
      StatusMessageView(String(localized: "검색을 준비하지 못했습니다", bundle: .module), symbol: .warning) {
        self.model.retryButtonTapped()
      }
    } else if !self.model.hasQuery {
      SnapList {
        Section {
          Text("사진 속 글자, 쇼핑몰·브랜드·대화 앱·지역, 카테고리, 여행 장소 이름으로 찾습니다.", bundle: .module)
            .foregroundStyle(.secondary)
        }
        self.notices
      }
    } else if let results = self.model.results {
      if results.isEmpty {
        SnapList {
          Section {
            // 검색어는 검색창에 그대로 보이므로 문구에 다시 넣지 않는다.
            StatusMessageView(
              empty: String(localized: "검색 결과가 없어요", bundle: .module),
              description: String(localized: "맞춤법을 확인하거나 다른 검색어로 찾아보세요.", bundle: .module)
            )
            .listRowBackground(Color.clear)
          }
          self.notices
        }
      } else if self.categoryModel.thumbnailScope != .search {
        // 다른 화면의 썸네일 칸이 이 화면 칸을 막지 않게, 썸네일 칸을 넘겨받은 뒤에 줄을 그린다(`CategoryView.content` 와 같은 이유).
        SnapLoadingDots()
      } else {
        self.list(results)
      }
    } else {
      SnapLoadingDots()
    }
  }

  private func list(_ results: SearchResults) -> some View {
    ScrollViewReader { proxy in
      self.listContent(results)
        // 상세에서 돌아와 다시 보일 때 이 방문의 돌아올 위치가 있으면 그 사진 줄이 보이게 한 번 스크롤한다(이미 보이면 움직이지 않고,
        // 지금 결과에 없으면 아무것도 하지 않는다).
        .onAppear {
          guard let target = self.categoryModel.detailReturn, target.origin.visit == self.visit else { return }
          self.categoryModel.detailReturnApplied(visit: self.visit)
          proxy.scrollTo(SearchPhotoRowID(image: target.id), anchor: nil)
        }
    }
  }

  private func listContent(_ results: SearchResults) -> some View {
    SnapList {
      if !results.categories.isEmpty {
        Section(String(localized: "카테고리", bundle: .module)) {
          ForEach(results.categories) { hit in
            NavigationLink(value: hit.category) {
              LabeledContent {
                Text(hit.category.countText(hit.count))
              } label: {
                CategoryLabel(category: hit.category)
              }
            }
            .matchedTransitionSource(id: hit.category, in: self.zoomNamespace)
          }
        }
      }
      if !results.trips.isEmpty {
        Section(String(localized: "여행", bundle: .module)) {
          ForEach(results.trips) { hit in
            NavigationLink(value: TripFolderRoute(trip: hit.trip)) {
              self.tripRow(hit)
            }
          }
        }
      }
      if !results.images.isEmpty {
        let pages = PhotoPages.pages(results.images.map(\.asset))
        let origin = PhotoDetailOrigin(visit: self.visit, section: 0)
        Section(String(localized: "사진 \(results.images.count)장", bundle: .module)) {
          ForEach(Array(results.images.enumerated()), id: \.element.rowID) { index, hit in
            NavigationLink(value: PhotoDetailRoute(pages: pages, index: index, origin: origin)) {
              SearchImageRow(categoryModel: self.categoryModel, hit: hit, calendar: self.model.calendar)
            }
            .environment(\.photoDetailOrigin, origin)
          }
        }
      }
      self.notices
    }
  }

  /// 여행 폴더 목록 줄과 같은 표시: 장소 이름과 기간·사진 수.
  private func tripRow(_ hit: SearchTripHit) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(hit.placeName)
        .lineLimit(1)
      Text(
        "\(TripPeriodText.text(hit.period, calendar: self.model.calendar)) · 사진 \(hit.trip.assetIDs.count)장",
        bundle: .module
      )
      .font(.snap(.subheadline))
      .foregroundStyle(.secondary)
    }
  }

  /// 아직 검색되지 않는 사진과 제한 접근 안내. 돌아가는 표시 없이 정적 문구다.
  @ViewBuilder
  private var notices: some View {
    let showsPending = self.model.loadState == .loaded && self.model.pendingTextCount > 0
    if showsPending || self.isLimited {
      Section {
        if showsPending {
          Text(
            """
            글자를 아직 읽지 않은 \(self.model.pendingTextCount)장은 검색되지 않습니다. \
            iCloud 에만 있는 사진은 기기에 내려받은 뒤 읽습니다.
            """,
            bundle: .module
          )
        }
        if self.isLimited {
          Text("선택한 사진에서만 찾습니다.", bundle: .module)
        }
      }
      .font(.snap(.footnote))
      .foregroundStyle(.secondary)
    }
  }
}

/// 사진 줄: 썸네일·날짜·맞은 곳 한 줄. 맞은 곳은 OCR 줄 원문이거나 묶음 값의 이름이다.
private struct SearchImageRow: View {
  let categoryModel: CategoryModel
  let hit: SearchHit
  let calendar: Calendar

  var body: some View {
    HStack(spacing: 12) {
      CategoryThumbnailCell(model: self.categoryModel, asset: self.hit.asset, scope: .search)
        .frame(width: 56, height: 56)
        .clipShape(.rect(cornerRadius: 8))
        .photoZoomSource(self.hit.asset.id, cornerRadius: 8)
        // 썸네일 설명에도 날짜가 있어 줄의 날짜가 두 번 읽히지 않게 한다.
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        self.dateText
          .font(.snap(.subheadline))
        Text(self.matchedText)
          .font(.snap(.caption))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer()
    }
  }

  private var dateText: Text {
    guard let date = self.hit.asset.creationDate else { return Text("날짜 없음", bundle: .module) }
    return Text(date, format: ReceiptDateText.dayStyle(calendar: self.calendar))
  }

  private var matchedText: String {
    switch self.hit.match {
    case let .line(line): line
    case let .group(title): title
    }
  }
}

/// 사진 줄 `ForEach` 의 id. 여행 줄 id(`SearchTripHit.id`)가 그 여행 첫 사진 식별자라, 같은 사진이 사진 줄에도 있으면
/// 돌아올 위치의 `scrollTo(사진 식별자)` 가 여행 줄로 갈 수 있어 다른 타입으로 둔다(`CleanupView` 의 묶음 `listID` 와 같은 처리).
private struct SearchPhotoRowID: Hashable {
  let image: ImageAsset.ID
}

private extension SearchHit {
  var rowID: SearchPhotoRowID {
    SearchPhotoRowID(image: self.id)
  }
}
