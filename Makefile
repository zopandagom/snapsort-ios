# 로컬·CI·Claude Code 가 모두 이 타깃을 쓴다. 명령을 바꿀 때는 여기만 고친다.
SHELL := /bin/bash
MISE := mise exec --

WORKSPACE := SnapSort.xcworkspace
SCHEME ?= SnapSort-Workspace
DESTINATION ?= platform=iOS Simulator,name=iPhone 17,OS=latest
RESULT_BUNDLE := build/TestResults.xcresult
# build·test 의 DerivedData. 현지화 검사(scripts/check-localization.py)가 컴파일러 .stringsdata 를 여기서 읽는다.
DERIVED_DATA := build/DerivedData

# fastlane 이 업데이트 확인·사용 통계로 네트워크에 나가지 않게 한다.
export FASTLANE_SKIP_UPDATE_CHECK := 1
export FASTLANE_OPT_OUT_USAGE := YES

.PHONY: bootstrap generate project build test test-hooks test-release-tag test-scripts mask-samples lint format clean \
	lanes release release-ipa store-screenshots

## 최초 1회: 도구 설치(Ruby 포함) + fastlane gem 설치(출시 도구) + git 훅 연결
bootstrap:
	mise install
	$(MISE) bundle install
	git config core.hooksPath .githooks

## 워크스페이스를 생성하고 Xcode 로 연다 (사람이 쓰는 타깃)
generate:
	$(MISE) tuist generate

## 생성만 하고 열지 않는다. build·test·CI 는 이 타깃을 거친다
project:
	$(MISE) tuist generate --no-open

build: project
	set -o pipefail && $(MISE) xcodebuild build \
		-workspace $(WORKSPACE) -scheme $(SCHEME) -destination '$(DESTINATION)' \
		-derivedDataPath $(DERIVED_DATA) \
		CODE_SIGNING_ALLOWED=NO | $(MISE) xcbeautify

test: project
	rm -rf $(RESULT_BUNDLE)
	$(MAKE) --no-print-directory test-hooks
	$(MAKE) --no-print-directory test-release-tag
	set -o pipefail && $(MISE) xcodebuild test \
		-workspace $(WORKSPACE) -scheme $(SCHEME) -destination '$(DESTINATION)' \
		-derivedDataPath $(DERIVED_DATA) \
		-resultBundlePath $(RESULT_BUNDLE) \
		CODE_SIGNING_ALLOWED=NO | $(MISE) xcbeautify
	# 현지화 빠짐 검사(번역 경로 밖 한국어·bundle: .module·카탈로그 ko/en). 위 테스트 빌드의 stringsdata 를 읽는다
	python3 -I scripts/check-localization.py --derived-data $(DERIVED_DATA)

## git 훅 동작 테스트: 임시 레포에서 main 커밋·머지 커밋·push 차단과 기능 브랜치 통과 확인 (make test 가 포함)
test-hooks:
	./.githooks/test-hooks.sh

## 출시 스크립트 테스트: 태그 검사·Release 노트 PR 목록·스토어 URL 검사(가짜 curl) (make test 가 포함)
test-release-tag:
	./.github/scripts/test-check-release-tag.sh
	./.github/scripts/test-release-notes.sh
	./.github/scripts/test-check-store-urls.sh

## scripts/ 의 개발 스크립트 테스트 (현지화 검사 단위 테스트 포함. scripts/·Makefile 이나 스크립트가 읽는 파일 — 분류 규칙·픽스처, 스토어 메타데이터·스크린샷·지원 페이지, Example 스토어 화면 표, 캡션 글꼴 — 이 바뀌면 /pr 이 실행. make test·CI 에는 들지 않는다)
## 시스템 python3(3.9)는 찾은 테스트가 0개여도 성공으로 끝나므로, 0개면 실패로 본다.
test-scripts:
	@out=$$(python3 -I -m unittest discover -s scripts -p 'test_*.py' 2>&1); status=$$?; echo "$$out"; \
	if grep -q '^Ran 0 tests' <<<"$$out"; then echo "FAIL 스크립트 테스트를 찾지 못했습니다 (scripts/test_*.py)" >&2; exit 1; fi; \
	exit $$status

## 기록 도구 샘플 초안의 OCR 줄을 가린다: make mask-samples FILE=<초안.json> (docs/CONVENTIONS.md §3)
mask-samples:
	$(if $(FILE),,$(error FILE=<초안.json> 이 필요합니다))
	python3 -I scripts/mask-samples.py "$(FILE)"

## 스토어 스크린샷을 언어별(ko·en-US) 6장씩 만든다 (iPhone 17 Pro Max 시뮬레이터, docs/CONVENTIONS.md §5). make test·CI 에는 들지 않는다
store-screenshots: project
	./scripts/store-screenshots.sh

## 출시 lane 목록 (Gemfile·Fastfile 이 읽히는지 확인. make bootstrap 의 bundle install 전제)
lanes:
	$(MISE) bundle exec fastlane lanes

## 출시: 태그 push 로 release.yml 이 실행한다 (docs/CONVENTIONS.md §5 태그 출시). 로컬은 RELEASE_SUBMIT=false 리허설만
## 환경 변수: RELEASE_VERSION RELEASE_SUBMIT ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH
release: project
	$(MISE) bundle exec fastlane ios release

## archive + export 만: RELEASE_VERSION=1.0.0 RELEASE_BUILD_NUMBER=1 make release-ipa (ASC_* 없으면 Xcode 계정으로 서명)
release-ipa: project
	$(MISE) bundle exec fastlane ios build_ipa

lint:
	$(MISE) swiftformat --lint .
	$(MISE) swiftlint lint --strict --quiet

format:
	$(MISE) swiftformat .
	$(MISE) swiftlint lint --fix --quiet

clean:
	$(MISE) tuist clean
	rm -rf build *.xcworkspace
	find . -path ./.git -prune -o \( -name '*.xcodeproj' -o -name Derived \) -prune -exec rm -rf {} +
