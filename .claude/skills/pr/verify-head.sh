#!/bin/bash
# base...HEAD(base 와 갈라진 지점 이후)에서 바뀐 파일을 보고, 마지막 커밋(HEAD) 시점만 한 번 검사한다.
# 중간 커밋은 의미 단위로 나눠 빌드가 깨질 수 있으므로 검사하지 않는다 (docs/CONVENTIONS.md §5).
# /pr 이 push 직전에 실행한다.
# 사용: verify-head.sh [base]   (기본: origin/main)
#   - 빌드에 영향을 주는 파일, make test 가 레포 코드에 돌리는 현지화 검사(scripts/check-localization.py): make lint && make test
#   - .githooks/: make test-hooks
#   - scripts/, 가리기 스크립트가 읽는 ClassificationRules.swift·픽스처, 스토어 검사가 읽는 fastlane/metadata·screenshots·site/support, 화면 키 대조 테스트가 읽는 Example StoreScreenshots.swift, 합성 테스트가 읽는 캡션 글꼴(DesignSystem Resources/Fonts),
#     타깃이 있는 Makefile: make test-scripts
#   - Gemfile·Gemfile.lock·fastlane/Fastfile·Appfile, Ruby 버전이 있는 .mise.toml, 타깃이 있는 Makefile: make lanes (make bootstrap 의 bundle install 전제)
#   - 출시 스크립트(.github/scripts/check-release-tag.sh·release-notes.sh·check-store-urls.sh·테스트), 타깃이 있는 Makefile: make test-release-tag
#   - .claude/settings.json: JSON 문법
#   - .github 의 YAML 파일(워크플로·dependabot): YAML 문법
#   - 그 외(문서 등)만 바뀌었으면: SKIP
# 작업 트리에서 그대로 실행하므로 커밋되지 않은 변경이 없어야 HEAD 를 검사한 것이 된다.
set -uo pipefail

base="${1:-origin/main}"
cd "$(git rev-parse --show-toplevel)" || exit 1
# base 가 없거나 검증할 커밋이 없으면 아무것도 확인하지 않은 채 성공으로 끝나므로 실패로 처리한다.
git rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "base 를 찾을 수 없습니다: $base (git fetch 필요?)" >&2; exit 1; }
[[ -n $(git rev-list "$base"..HEAD) ]] || { echo "$base..HEAD 에 검증할 커밋이 없습니다." >&2; exit 1; }
[[ -z $(git status --porcelain) ]] || { echo "커밋되지 않은 변경이 있어 HEAD 만 검사할 수 없습니다." >&2; exit 1; }

subject=$(git log -1 --format='%h %s' HEAD)
files=$(git diff --name-only "$base"...HEAD)
build_paths='^(Projects/|Tuist/|Workspace\.swift|Tuist\.swift|Makefile|\.mise\.toml|\.swiftlint\.yml|\.swiftformat|scripts/check-localization\.py)'
checks=()
grep -Eq "$build_paths" <<<"$files" && checks+=("make lint" "make test")
grep -q '^\.githooks/' <<<"$files" && checks+=("make test-hooks")
grep -Eq '^(scripts/|Makefile$|fastlane/(metadata|screenshots)/|site/support/|Projects/Features/Library/Example/StoreScreenshots\.swift$|Projects/Shared/DesignSystem/Resources/Fonts/|Projects/Shared/Core/Sources/ClassificationRules\.swift$|Projects/Shared/Core/Tests/Fixtures/ClassificationSamples\.json$)' <<<"$files" &&
  checks+=("make test-scripts")
grep -Eq '^(Gemfile|Gemfile\.lock|fastlane/(Fastfile|Appfile)|\.mise\.toml|Makefile)$' <<<"$files" && checks+=("make lanes")
grep -Eq '^(\.github/scripts/((check|test-check)-(release-tag|store-urls)|(test-)?release-notes)\.sh|Makefile)$' <<<"$files" && checks+=("make test-release-tag")
grep -q '^\.claude/settings\.json$' <<<"$files" && checks+=("jq empty .claude/settings.json")
grep -Eq '^\.github/.*\.ya?ml$' <<<"$files" &&
  checks+=("ruby -ryaml -e 'Dir[\".github/**/*.y*ml\"].each { |f| YAML.load_file(f) }'")

if ((${#checks[@]} == 0)); then
  echo "SKIP  $subject (검사할 파일 없음)"
  exit 0
fi

log=$(mktemp "${TMPDIR:-/tmp}/snapsort-verify.XXXXXX")
trap 'rm -f "$log"' EXIT
for check in "${checks[@]}"; do
  if ! bash -c "$check" >>"$log" 2>&1; then
    echo "FAIL  $subject ($check)"
    grep -E '^FAIL|❌|error|✖|failed|Error' "$log" | head -10 | sed 's/^/      /'
    exit 1
  fi
done
echo "PASS  $subject (${checks[*]})"
