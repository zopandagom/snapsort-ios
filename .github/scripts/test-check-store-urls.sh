#!/bin/bash
# check-store-urls.sh 가 열리지 않는 스토어 URL 을 실패로 보는지 가짜 curl 로 확인한다 (네트워크 없음).
# make test-release-tag 가 실행하고, make test(로컬·CI)가 그것을 포함한다.
# 사용: test-check-store-urls.sh [검사 스크립트]   (기본: 이 스크립트 옆의 check-store-urls.sh)
#   1 모두 200 통과, 2 404 실패, 3 받기 실패는 curl 오류 첫 줄과 함께 실패, 4 빈 URL 파일 실패, 5 URL 파일 없음 실패, 6 폴더 없음 실패
# 출력 문구를 비교하므로 check-store-urls.sh 의 형식을 바꾸면 여기도 고친다.
set -euo pipefail

check="${1:-$(dirname "${BASH_SOURCE[0]}")/check-store-urls.sh}"
check="$(cd "$(dirname "$check")" && pwd)/$(basename "$check")"
[[ -x "$check" ]] || { echo "검사 스크립트를 실행할 수 없습니다: $check" >&2; exit 1; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/snapsort-store-urls.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# 가짜 curl: 마지막 인자(URL)를 codes 파일에서 찾아 그 상태를 쓴다. "fail" 이면 curl 처럼 0 아닌 값으로 끝난다.
cat >"$tmp/curl" <<'EOF'
#!/bin/bash
url="${!#}"
code=$(awk -v u="$url" '$1 == u { print $2 }' "$FAKE_CODES")
[[ "$code" == fail ]] && { echo "curl: (6) Could not resolve host" >&2; exit 6; }
printf '%s' "${code:-000}"
EOF
chmod +x "$tmp/curl"
export CURL="$tmp/curl" FAKE_CODES="$tmp/codes"

failures=0
ok() { echo "ok   $1"; }
fail() {
  echo "FAIL $1: $2"
  [[ -z ${3:-} ]] || sed -n '1,12s/^/       /p' <<<"$3"
  failures=$((failures + 1))
}

# metadata <폴더> <언어/파일=URL>…: 메타데이터 폴더를 새로 만든다.
metadata() {
  local dir="$1"
  shift
  rm -rf "$dir"
  mkdir -p "$dir"
  for entry in "$@"; do
    mkdir -p "$dir/$(dirname "${entry%%=*}")"
    printf '%s\n' "${entry#*=}" >"$dir/${entry%%=*}"
  done
}

# run <이름> <기대 종료(pass|fail)> <stderr 에 있어야 할 문구> <폴더>
run() {
  local name="$1" want="$2" needle="$3" dir="$4" s
  "$check" "$dir" >"$tmp/out" 2>"$tmp/err" && s=0 || s=$?
  if [[ "$want" == pass ]]; then
    if ((s != 0)); then
      fail "$name" "통과해야 하는데 실패했습니다 (종료 $s)" "$(<"$tmp/err")"
    elif ! grep -qF "$needle" "$tmp/out"; then
      fail "$name" "출력에 '$needle' 가 없습니다" "$(<"$tmp/out")"
    else
      ok "$name"
    fi
  else
    if ((s == 0)); then
      fail "$name" "실패해야 하는데 통과했습니다" "$(<"$tmp/out")"
    elif ! grep -qF "$needle" "$tmp/err"; then
      fail "$name" "오류에 '$needle' 가 없습니다" "$(<"$tmp/err")"
    else
      ok "$name"
    fi
  fi
}

dir="$tmp/metadata"
cat >"$tmp/codes" <<'EOF'
https://example.invalid/privacy/ 200
https://example.invalid/support/ 200
https://example.invalid/privacy/en/ 404
https://example.invalid/support/en/ fail
EOF

metadata "$dir" ko/privacy_url.txt=https://example.invalid/privacy/ ko/support_url.txt=https://example.invalid/support/
run "1 모두 200 이면 통과" pass "OK 스토어 URL 2개" "$dir"

metadata "$dir" ko/privacy_url.txt=https://example.invalid/privacy/ en-US/privacy_url.txt=https://example.invalid/privacy/en/
run "2 404 는 실패" fail "en-US/privacy_url.txt https://example.invalid/privacy/en/ → 404" "$dir"

metadata "$dir" ko/support_url.txt=https://example.invalid/support/ en-US/support_url.txt=https://example.invalid/support/en/
run "3 받기 실패는 curl 오류와 함께 실패" fail "en-US/support_url.txt https://example.invalid/support/en/ → 받기 실패 (curl: (6) Could not resolve host)" "$dir"

metadata "$dir" ko/privacy_url.txt=https://example.invalid/privacy/ ko/support_url.txt=
run "4 빈 URL 파일은 실패" fail "ko/support_url.txt 가 비어 있습니다" "$dir"

metadata "$dir" ko/name.txt=이름
run "5 URL 파일이 없으면 실패" fail "URL 파일(<언어>/*_url.txt)이 없습니다" "$dir"

run "6 폴더가 없으면 실패" fail "메타데이터 폴더가 없습니다" "$tmp/none"

if ((failures > 0)); then
  echo "FAIL 스토어 URL 검사 테스트 ${failures}개"
  exit 1
fi
echo "OK 스토어 URL 검사 테스트"
