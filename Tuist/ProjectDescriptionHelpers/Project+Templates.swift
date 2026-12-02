import ProjectDescription

public enum Env {
  public static let appName = "SnapSort"
  /// 홈 화면·알림에 보이는 이름. 타깃·모듈 이름(`appName`)과 따로 둔다. 영어 이름(Kipsy)은 App 의 `Resources/InfoPlist.xcstrings` 에 있다.
  public static let displayName = "간직함"
  public static let bundleIdPrefix = "com.zopandagom.snapsort"
  public static let destinations: Destinations = [.iPhone]
  /// Foundation Models 가 동작하는 최소 버전.
  public static let deploymentTargets: DeploymentTargets = .iOS("26.0")
  /// Apple Developer Program 팀. 실기기 빌드는 Xcode 자동 서명으로 프로비저닝한다.
  static let developmentTeam = "XHV4ZL5K8T"

  /// 로컬 빌드의 버전·빌드 번호 기본값. 출시 빌드(fastlane `release`)는 태그 버전과 ASC 최신 빌드 번호 + 1 로
  /// 덮어쓴다(docs/ARCHITECTURE.md §2 버전).
  public static let marketingVersion = "1.0.0"
  public static let currentProjectVersion = "1"

  /// 개발 지역. 지원하지 않는 언어(일본어 등)의 기기는 이 언어로 떨어진다(docs/ARCHITECTURE.md §2 빌드 설정).
  static let developmentRegion = "en"
  /// 앱이 지원하는 언어. 앱·위젯·Example 의 Info.plist `CFBundleLocalizations` 와 프로젝트 known regions 의 단일 출처.
  /// 메인 번들에 이 목록이 있어야 `Locale.current`·모듈 번들의 언어 선택이 기기 언어를 따른다.
  static let localizations: [String] = ["ko", "en"]
  static let projectOptions: Project.Options = .options(
    defaultKnownRegions: ["en", "ko"],
    developmentRegion: Self.developmentRegion
  )
  static let localizationsInfoPlist: [String: Plist.Value] = [
    "CFBundleLocalizations": .array(Self.localizations.map { .string($0) }),
  ]

  static let baseSettings: SettingsDictionary = [
    "SWIFT_VERSION": "6.0",
    "SWIFT_STRICT_CONCURRENCY": "complete",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "CODE_SIGN_STYLE": "Automatic",
    "DEVELOPMENT_TEAM": .string(Self.developmentTeam),
    "MARKETING_VERSION": .string(Self.marketingVersion),
    "CURRENT_PROJECT_VERSION": .string(Self.currentProjectVersion),
    // 컴파일러가 현지화 키(형식 지정자까지 정확한 값)를 .stringsdata 로 낸다. scripts/check-localization.py 가 읽는다.
    "SWIFT_EMIT_LOC_STRINGS": "YES",
  ]

  /// 앱·위젯 Info.plist 의 버전을 빌드 설정에서 읽게 한다(Tuist 기본은 리터럴 1.0/1). 둘이 다르면 업로드가 거절된다.
  static let versionInfoPlist: [String: Plist.Value] = [
    "CFBundleShortVersionString": "$(MARKETING_VERSION)",
    "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
  ]

  /// 앱과 위젯이 저장소를 함께 쓰는 App Group. 이름의 단일 출처이며, Swift 코드는 Info.plist 의
  /// `appGroupInfoKey` 로 읽는다 (docs/ARCHITECTURE.md §4 저장소).
  public static let appGroupIdentifier = "group.com.zopandagom.snapsort"
  public static let appGroupInfoKey = "SnapSortAppGroupIdentifier"

  /// 서명 없는 빌드(`CODE_SIGNING_ALLOWED=NO`)에는 들어가지 않아 group 컨테이너가 nil 이다. 그때 앱은 옛 위치를 쓴다.
  static let appGroupEntitlements: Entitlements = .dictionary([
    "com.apple.security.application-groups": .array([.string(Self.appGroupIdentifier)]),
  ])

  /// 앱이 닫혀 있을 때의 분류 BG 처리 작업 식별자. 이름의 단일 출처이며, Swift 코드는 Info.plist 의
  /// `BGTaskSchedulerPermittedIdentifiers` 를 `BackgroundIndexingClientImpl.TaskIdentifiers` 로 읽는다
  /// (와일드카드가 아닌 값 = 처리 작업, `.*` 로 끝나는 값 = 계속 처리 작업, docs/ARCHITECTURE.md §4 인덱싱).
  public static let backgroundIndexingTaskIdentifier = "com.zopandagom.snapsort.indexing"
  /// 사용자가 시작한 계속 처리 분류(`BGContinuedProcessingTask`)의 와일드카드 식별자. 이름의 단일 출처이며,
  /// Impl 이 `*` 자리에 고정 접미사를 붙인 구체 식별자로 등록·제출한다(와일드카드 그대로는 등록되지 않는다).
  public static let continuedIndexingTaskIdentifierPattern = "com.zopandagom.snapsort.continuedIndexing.*"

  /// DesignSystem 리소스 번들의 글꼴 파일(`Projects/Shared/DesignSystem/Resources/Fonts`). 위젯 Extension 은 시스템이 렌더링 전에 등록하도록
  /// Info.plist `UIAppFonts` 에 번들 안 경로로 둔다(앱은 `SnapFont` 의 실행 중 등록만 쓴다). 글꼴 파일을 바꾸면 여기도 고친다.
  static let designSystemFontPaths: [Plist.Value] = [
    "NanumSquareRoundOTFR",
    "NanumSquareRoundOTFB",
    "NanumSquareRoundOTFEB",
  ]
  .map { .string("DesignSystem_DesignSystem.bundle/\($0).otf") }

  static func bundleId(_ name: String) -> String {
    "\(self.bundleIdPrefix).\(name.lowercased())"
  }
}

public extension Project {
  /// 앱 조립 지점. Feature 와 Client Impl 을 모두 알고 있는 두 조립 지점(App·Extension) 중 앱.
  static func app(infoPlist: [String: Plist.Value], dependencies: [TargetDependency]) -> Project {
    Project(
      name: "App",
      options: Env.projectOptions,
      settings: .settings(base: Env.baseSettings),
      targets: [
        .target(
          name: Env.appName,
          destinations: Env.destinations,
          product: .app,
          bundleId: Env.bundleIdPrefix,
          deploymentTargets: Env.deploymentTargets,
          infoPlist: .extendingDefault(with: infoPlist
            .merging(Env.versionInfoPlist.merging(Env.localizationsInfoPlist) { $1 }.merging([
              "UILaunchScreen": [:],
              // 수출 규정: 표준 암호화(HTTPS 등 OS 제공)만 쓰거나 쓰지 않는다. 위젯은 앱 번들 안이라 앱 값이 적용된다.
              "ITSAppUsesNonExemptEncryption": false,
              Env.appGroupInfoKey: .string(Env.appGroupIdentifier),
              // 분류 BG 처리 작업(충전 중)과 계속 처리 작업(사용자 시작). 식별자는 App 이 이 목록에서 읽는다.
              "BGTaskSchedulerPermittedIdentifiers": [
                .string(Env.backgroundIndexingTaskIdentifier),
                .string(Env.continuedIndexingTaskIdentifierPattern),
              ],
              "UIBackgroundModes": ["processing"],
            ]) { $1 }) { $1 }),
          buildableFolders: ["Sources", "Resources"],
          entitlements: Env.appGroupEntitlements,
          dependencies: dependencies
        ),
      ]
    )
  }

  /// 앱 확장 조립 지점(위젯 등). Feature 와 Client Impl 을 조립하며, App 이 의존해 임베드한다.
  /// 타깃은 하나(`SnapSort<Name>`)이고 App 과 같은 App Group 을 쓴다.
  static func appExtension(_ appExtension: AppExtension, dependencies: [TargetDependency]) -> Project {
    Project(
      name: appExtension.rawValue,
      options: Env.projectOptions,
      settings: .settings(base: Env.baseSettings),
      targets: [
        .target(
          name: appExtension.name,
          destinations: Env.destinations,
          product: .appExtension,
          bundleId: Env.bundleId(appExtension.rawValue),
          deploymentTargets: Env.deploymentTargets,
          infoPlist: .extendingDefault(with: Env.versionInfoPlist.merging(Env.localizationsInfoPlist) { $1 }.merging([
            "CFBundleDisplayName": .string(Env.displayName),
            "NSExtension": [
              "NSExtensionPointIdentifier": "com.apple.widgetkit-extension",
            ],
            Env.appGroupInfoKey: .string(Env.appGroupIdentifier),
            "UIAppFonts": .array(Env.designSystemFontPaths),
          ]) { $1 }),
          buildableFolders: ["Sources"],
          entitlements: Env.appGroupEntitlements,
          dependencies: dependencies
        ),
      ]
    )
  }

  /// Client 모듈: Interface(프로토콜·값 타입) / Impl(Apple 프레임워크 구현 또는 다른 Client 조합) / Testing(Fake) / Tests.
  /// - Parameters:
  ///   - shared: Client 가 사용하는 Shared 모듈. 네 타깃 모두에 연결된다.
  ///   - clients: Impl 이 조합하는 다른 Client (예: Indexing 이 쓰는 PhotoLibrary·ImageAnalysis·PhotoStore·Classifier).
  ///     Impl 에는 Interface 가, Tests 에는 Interface 와 Fake 가 든 Testing 이 연결된다.
  static func client(
    _ client: Client,
    shared: [Shared] = [],
    clients: [Client] = [],
    interfaceDependencies: [TargetDependency] = [],
    implDependencies: [TargetDependency] = []
  ) -> Project {
    let shared = shared.map { TargetDependency.shared($0) }
    let otherInterfaces = clients.map { TargetDependency.client(interface: $0) }
    let otherTestings = clients.map { TargetDependency.client(testing: $0) }
    return Project(
      name: client.rawValue,
      options: Env.projectOptions,
      settings: .settings(base: Env.baseSettings),
      targets: [
        .module(name: client.interface, sources: "Interface", dependencies: shared + interfaceDependencies),
        .module(
          name: client.impl,
          sources: "Impl",
          dependencies: [.target(name: client.interface)] + shared + otherInterfaces + implDependencies
        ),
        .module(
          name: client.testing,
          sources: "Testing",
          dependencies: [.target(name: client.interface)] + shared
        ),
        .tests(
          name: client.tests,
          dependencies: [.target(name: client.impl), .target(name: client.testing)] + shared + otherInterfaces
            + otherTestings
        ),
      ]
    )
  }

  /// Feature 모듈: Feature(Model + View) / Tests / Example(Fake 로 단독 실행되는 데모 앱).
  /// - Parameters:
  ///   - clients: Feature 가 사용하는 Client. Feature 에는 Interface 가, Tests·Example 에는 Testing 이 연결된다.
  ///   - shared: Feature 가 사용하는 Shared 모듈. Feature·Tests·Example 모두에 연결된다.
  ///   - hasResources: `Resources` 폴더(사용자 문구 `Localizable.xcstrings` 등)를 함께 넣는다. Tuist 가 리소스 번들과
  ///     `Bundle.module` 을 만들고, 이 Feature 를 쓰는 앱·위젯·Example 에 번들을 담는다.
  static func feature(
    _ feature: Feature,
    clients: [Client] = [],
    shared: [Shared] = [],
    hasResources: Bool = false
  ) -> Project {
    let testing = clients.map { TargetDependency.client(testing: $0) }
    let shared = shared.map { TargetDependency.shared($0) }
    return Project(
      name: feature.name,
      // App 과 같은 개발 언어·언어 목록. Example 도 Info.plist `CFBundleLocalizations` 가 있어 실제 앱처럼
      // 시뮬레이터 언어(실행 인자 `-AppleLanguages`)를 따른다(한국어 기기면 문구·날짜 서식 모두 한국어).
      options: Env.projectOptions,
      settings: .settings(base: Env.baseSettings),
      targets: [
        .module(
          name: feature.name,
          sources: "Sources",
          resources: hasResources ? "Resources" : nil,
          dependencies: clients.map { .client(interface: $0) } + shared
        ),
        .tests(name: feature.tests, dependencies: [.target(name: feature.name)] + testing + shared),
        .target(
          name: feature.example,
          destinations: Env.destinations,
          product: .app,
          bundleId: Env.bundleId(feature.example),
          deploymentTargets: Env.deploymentTargets,
          infoPlist: .extendingDefault(with: Env.localizationsInfoPlist.merging(["UILaunchScreen": [:]]) { $1 }),
          buildableFolders: ["Example"],
          dependencies: [.target(name: feature.name)] + testing + shared
        ),
      ]
    )
  }

  /// Shared 모듈: 모듈 / Tests. 다른 모듈에 의존하지 않는다.
  /// - Parameter hasResources: `Resources` 폴더(글꼴 등)를 함께 넣는다. 정적 프레임워크라 Tuist 가 리소스 번들과
  ///   `Bundle.module` 을 만들고, 이 모듈을 쓰는 앱·위젯·Example 에 번들을 담는다.
  static func shared(_ shared: Shared, hasResources: Bool = false) -> Project {
    Project(
      name: shared.name,
      options: Env.projectOptions,
      settings: .settings(base: Env.baseSettings),
      targets: [
        .module(name: shared.name, sources: "Sources", resources: hasResources ? "Resources" : nil, dependencies: []),
        .tests(name: shared.tests, dependencies: [.target(name: shared.name)]),
      ]
    )
  }
}

extension Target {
  static func module(
    name: String,
    sources: String,
    resources: String? = nil,
    dependencies: [TargetDependency]
  ) -> Target {
    .target(
      name: name,
      destinations: Env.destinations,
      product: .staticFramework,
      bundleId: Env.bundleId(name),
      deploymentTargets: Env.deploymentTargets,
      buildableFolders: ([sources] + (resources.map { [$0] } ?? [])).map { .folder(.relativeToManifest($0)) },
      dependencies: dependencies
    )
  }

  static func tests(name: String, dependencies: [TargetDependency]) -> Target {
    .target(
      name: name,
      destinations: Env.destinations,
      product: .unitTests,
      bundleId: Env.bundleId(name),
      deploymentTargets: Env.deploymentTargets,
      buildableFolders: ["Tests"],
      dependencies: dependencies
    )
  }
}
