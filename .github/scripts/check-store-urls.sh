#!/bin/bash
# 스토어 메타데이터의 URL(개인정보 처리방침·지원 페이지)이 열리는지 검사한다 (docs/CONVENTIONS.md §5 태그 출시).
# 부르는 곳: .github/workflows/release.yml check 잡(macOS 빌드 전).
# 테스트: make test-release-tag (.github/scripts/test-check-store-urls.sh, make test·CI 포함).
# 문구는 테스트가 확인하므로 바꾸면 테스트도 고친다.
#
# 사용: check-store-urls.sh [메타데이터 폴더]   (기본: 레포의 fastlane/metadata)
#   언어 폴더의 *_url.txt 마다 그 주소를 받아(리다이렉트 따라감) 최종 응답이 200 이면 통과.
#   URL 파일이 하나도 없거나, 비었거나, 받기 실패·200 이 아니면 그 파일과 상태(받기 실패면 curl 오류 첫 줄, 없으면 종료 코드)를 알리고 1.
#   URL 하나는 시도마다 10초, 30초가 지나면 다시 시도하지 않아 최대 약 40초다(release.yml check 잡 한도 5분 안에 실패 기록을 남기려고).
#   Pages 배포가 실패해 페이지가 없는 채로 심사 제출되는 것을 막는다. 고칠 곳은 레포 밖(Pages 다시 배포)이라
#   고친 뒤 같은 실행을 Re-run 한다.
# 환경 변수 CURL: 쓸 curl (테스트가 가짜로 바꾼다. 기본 curl).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
metadata="${1:-$root/fastlane/metadata}"
curl="${CURL:-curl}"

[[ -d "$metadata" ]] || { echo "FAIL 스토어 URL: 메타데이터 폴더가 없습니다: $metadata" >&2; exit 1; }

shopt -s nullglob
files=("$metadata"/*/*_url.txt)
((${#files[@]} > 0)) || { echo "FAIL 스토어 URL: URL 파일(<언어>/*_url.txt)이 없습니다: $metadata" >&2; exit 1; }

err=$(mktemp "${TMPDIR:-/tmp}/snapsort-store-urls.XXXXXX")
trap 'rm -f "$err"' EXIT

failures=0
for file in "${files[@]}"; do
  label="${file#"$metadata"/}"
  url="$(tr -d '[:space:]' <"$file")"
  if [[ -z "$url" ]]; then
    echo "FAIL 스토어 URL: $label 가 비어 있습니다" >&2
    failures=$((failures + 1))
    continue
  fi
  if code=$("$curl" -sS -L --max-time 10 --retry 2 --retry-max-time 30 -o /dev/null -w '%{http_code}' "$url" 2>"$err"); then
    :
  else
    status=$?
    reason=$(head -n 1 "$err")
    code="받기 실패 (${reason:-curl 종료 $status})"
  fi
  if [[ "$code" == 200 ]]; then
    echo "ok   $label $url"
  else
    echo "FAIL 스토어 URL: $label $url → $code" >&2
    failures=$((failures + 1))
  fi
done

if ((failures > 0)); then
  echo "FAIL 스토어 URL: ${failures}개가 열리지 않습니다. Pages 배포(Actions → Pages)를 확인하세요" >&2
  exit 1
fi
echo "OK 스토어 URL ${#files[@]}개"
