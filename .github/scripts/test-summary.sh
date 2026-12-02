#!/bin/bash
# xcresult 를 PR 코멘트용 마크다운으로 요약해 stdout 으로 낸다. CI test 잡이 쓴다.
# 사용: .github/scripts/test-summary.sh build/TestResults.xcresult [make test 단계 결과: success|failure]
# 결과 번들이 없거나 테스트가 하나도 돌지 않았으면 빌드 또는 훅·출시 스크립트 테스트 실패로 본다 (make test 는 xcodebuild 전에 훅 테스트와 출시 스크립트 테스트를 돌리고, 실패하면 결과 번들 없이 멈춘다).
# 테스트가 모두 통과했는데 단계 결과가 failure 면 xcodebuild 뒤의 현지화 빠짐 검사(scripts/check-localization.py) 실패로 본다 (결과 번들에는 원인이 없다).
# 실패 메시지에 ``` 가 들어 있어도 깨지지 않도록 코드 블록은 백틱 4개, 테스트 이름은 이중 백틱으로 감싼다.
set -uo pipefail

bundle="${1:?xcresult 경로가 필요합니다}"
step_outcome="${2:-}"
run_url="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}"
max_failures=20
max_text=1000

summary=""
[[ -d "$bundle" ]] && summary=$(xcrun xcresulttool get test-results summary --path "$bundle" --compact 2>/dev/null)

if [[ -z "$summary" ]] || [[ $(jq '.totalTestCount // 0' <<<"$summary") -eq 0 ]]; then
  echo "### ❌ 빌드 또는 훅·출시 스크립트 테스트 실패"
  echo "테스트 결과가 없습니다. [실행 로그]($run_url)에서 빌드 오류(\`❌\`·\`error:\` 줄)나 훅·출시 스크립트 테스트의 \`FAIL\` 줄을 확인하세요."
  exit 0
fi

jq -r --arg run_url "$run_url" --arg step_outcome "$step_outcome" --argjson max_failures "$max_failures" --argjson max_text "$max_text" '
  def dur: (.finishTime - .startTime) | floor | "\(. / 60 | floor)분 \(. % 60)초";
  def clip: if length > $max_text then .[:$max_text] + "…" else . end;
  (if .result != "Passed" then "### ❌ 테스트 실패"
   elif $step_outcome == "failure" then
     "### ❌ 현지화 검사 실패",
     "",
     "테스트는 모두 통과했지만 `make test` 끝의 현지화 빠짐 검사가 실패했습니다. [실행 로그](\($run_url))의 `FAIL <파일>:<줄> <이유>` 줄을 확인하세요."
   else "### ✅ 테스트 통과" end),
  "",
  "| 전체 | 통과 | 실패 | 건너뜀 | 소요 |",
  "|---|---|---|---|---|",
  "| \(.totalTestCount) | \(.passedTests) | \(.failedTests) | \(.skippedTests) | \(dur) |",
  "",
  (.devicesAndConfigurations[0].device // empty | "기기: \(.deviceName) (\(.platform) \(.osVersion)) · [실행 로그](\($run_url))"),
  (if (.testFailures | length) > 0 then
    "",
    "<details open><summary>실패한 테스트 (\(.testFailures | length))</summary>",
    "",
    (.testFailures[:$max_failures][] |
      "**\(.targetName)** › `` \(.testName) ``",
      "````",
      (.failureText // "" | clip),
      "````",
      ""),
    (if (.testFailures | length) > $max_failures then "외 \((.testFailures | length) - $max_failures)건은 실행 로그를 확인하세요." else empty end),
    "</details>"
  else empty end)
' <<<"$summary"
