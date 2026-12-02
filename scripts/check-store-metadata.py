#!/usr/bin/env python3
"""스토어 메타데이터·캡션·지원 페이지 문구를 검사한다 (docs/CONVENTIONS.md §5). make test-scripts 가 실제 파일로 돌린다.

사용: scripts/check-store-metadata.py [--metadata DIR] [--captions FILE ...] [--support FILE ...]
기본값은 레포의 fastlane/metadata, 캡션 scripts/store-captions.tsv·scripts/store-captions.en-US.tsv,
지원 페이지 site/support/index.html·site/support/en/index.html 이다.

검사 (언어 폴더는 LANGUAGES = ko, en-US. 언어마다 같은 규칙):
- 필요한 파일이 있고 비어 있지 않음(언어 폴더의 name·subtitle·keywords·promotional_text·description·support_url·privacy_url,
  루트의 copyright·primary_category). LANGUAGES 밖의 언어 폴더가 있으면 실패(deliver 는 폴더로 언어를 찾는다).
- 글자 수: name·subtitle ≤ 30, promotional_text ≤ 170, description·release_notes(있으면) ≤ 4000.
- release_notes: ko 에 있으면 다른 언어에도 있어야 한다(업데이트 버전은 언어마다 필요하다).
- keywords: UTF-8 ≤ 100 바이트(ASC 는 "100 bytes", 인코딩은 미확인이라 보수적으로), 쉼표로 나눈 항목에 빈 항목 없음,
  항목이 이름·부제의 낱말과 겹치면 실패(이미 검색에 걸리는 낱말의 중복).
  ko: 이름·부제 낱말(공백·쉼표·하이픈으로 나눔, 2글자 이상)과 같거나 그 낱말을 포함하면 실패.
  en-US: 소문자로 낱말 단위 비교. 이름·부제 낱말(3글자 이상)과 항목의 낱말이 같거나, 끝 s 하나를 떼고 같으면 실패.
- URL 파일(*_url.txt)은 https:// 로 시작.
- '기프티콘'(다른 회사 서비스 이름)과 대소문자 무시 'gifticon' 이 스토어 문구(URL 파일 말고 모든 .txt)·캡션 열·지원 페이지에
  있으면 실패. 앱 화면의 카테고리 이름은 범위 밖이라 스크린샷 그림은 검사하지 않는다.
키워드 항목 "2자 초과" 규칙은 글자/바이트 기준이 확인되지 않아 검사하지 않는다.
"""

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGUAGES = ["ko", "en-US"]  # 첫 언어가 기준(release_notes 짝). 스크린샷 폴더(check-store-screenshots.sh)와 같은 목록
REQUIRED_LOCALIZED = [
    "name",
    "subtitle",
    "keywords",
    "promotional_text",
    "description",
    "support_url",
    "privacy_url",
]
REQUIRED_ROOT = ["copyright", "primary_category"]
CHAR_LIMITS = {"name": 30, "subtitle": 30, "promotional_text": 170, "description": 4000, "release_notes": 4000}
KEYWORDS_BYTE_LIMIT = 100
# 한국어 '기프티콘'과 영어 'gifticon'(대소문자 무시)은 다른 회사 서비스 이름이다. 스토어 문구는 일반어(모바일 쿠폰·mobile coupon)로.
BANNED_PATTERNS = [("기프티콘", re.compile("기프티콘")), ("gifticon", re.compile("gifticon", re.IGNORECASE))]


def read(path):
    return path.read_text(encoding="utf-8").strip()


def words(text):
    return [w for w in re.split(r"[\s,\-]+", text) if len(w) >= 2]


def latin_words(text):
    """en-US 키워드 대조용 낱말: 소문자, 글자·숫자·아포스트로피 연속, 끝 s 하나를 뗀 형태."""
    return {stem(w) for w in re.findall(r"[a-z0-9']+", text.lower())}


def stem(word):
    return word[:-1] if len(word) > 3 and word.endswith("s") and not word.endswith("ss") else word


def keyword_overlap(language, item, name_subtitle):
    """항목이 이름·부제와 겹치는 낱말 목록."""
    if language == "ko":
        return sorted(word for word in set(words(name_subtitle)) if word in item)
    taken = {stem(w) for w in re.findall(r"[a-z0-9']+", name_subtitle.lower()) if len(w) >= 3}
    return sorted(latin_words(item) & taken)


def check_language(metadata, language):
    errors = []
    localized = metadata / language
    for key in REQUIRED_LOCALIZED:
        path = localized / f"{key}.txt"
        if not path.is_file() or not read(path):
            errors.append(f"{language}/{key}.txt 가 없거나 비어 있습니다")

    for key, limit in CHAR_LIMITS.items():
        path = localized / f"{key}.txt"
        if path.is_file() and len(read(path)) > limit:
            errors.append(f"{language}/{key}.txt 가 {limit}자를 넘습니다 ({len(read(path))}자)")

    keywords_path = localized / "keywords.txt"
    if keywords_path.is_file():
        keywords = read(keywords_path)
        size = len(keywords.encode("utf-8"))
        if size > KEYWORDS_BYTE_LIMIT:
            errors.append(f"{language}/keywords.txt 가 {KEYWORDS_BYTE_LIMIT}바이트를 넘습니다 ({size}바이트, UTF-8)")
        items = [item.strip() for item in keywords.split(",")]
        if any(not item for item in items):
            errors.append(f"{language}/keywords.txt 에 빈 항목이 있습니다")
        name_subtitle = " ".join(
            read(localized / f"{key}.txt") for key in ("name", "subtitle") if (localized / f"{key}.txt").is_file()
        )
        for item in items:
            hits = keyword_overlap(language, item, name_subtitle)
            if hits:
                errors.append(f"{language}/keywords.txt 항목 '{item}' 에 이름·부제 낱말이 있습니다: {', '.join(hits)}")
    return errors


def check_metadata(metadata):
    errors = []
    for language in LANGUAGES:
        errors += check_language(metadata, language)
    if metadata.is_dir():
        extra = sorted(p.name for p in metadata.iterdir() if p.is_dir() and p.name not in LANGUAGES)
        if extra:
            errors.append(f"검사 목록(LANGUAGES)에 없는 언어 폴더가 있습니다: {', '.join(extra)}")
    for key in REQUIRED_ROOT:
        path = metadata / f"{key}.txt"
        if not path.is_file() or not read(path):
            errors.append(f"{key}.txt 가 없거나 비어 있습니다")

    base = LANGUAGES[0]
    if (metadata / base / "release_notes.txt").is_file():
        for language in LANGUAGES[1:]:
            if not (metadata / language / "release_notes.txt").is_file():
                errors.append(f"{base}/release_notes.txt 가 있는데 {language}/release_notes.txt 가 없습니다")

    for path in sorted(metadata.rglob("*.txt")):
        relative = path.relative_to(metadata)
        text = read(path)
        if path.name.endswith("_url.txt"):
            if text and not text.startswith("https://"):
                errors.append(f"{relative} 가 https:// 로 시작하지 않습니다")
            continue
        errors += banned_word_errors(text, str(relative))
    return errors


def banned_word_errors(text, label):
    return [
        f"{label} 에 '{word}' 가 있습니다 (스토어 문구에서는 '모바일 쿠폰'·'쿠폰', 영어는 'mobile coupon'·'coupon')"
        for word, pattern in BANNED_PATTERNS
        if pattern.search(text)
    ]


def check_captions(captions):
    if not captions.is_file():
        return [f"캡션 파일이 없습니다: {captions}"]
    errors = []
    for number, line in enumerate(captions.read_text(encoding="utf-8").splitlines(), start=1):
        if not line.strip() or line.startswith("#"):
            continue
        text = "\t".join(line.split("\t")[1:])  # 첫 열(파일 이름 줄기)은 스토어에 보이지 않는다
        errors += banned_word_errors(text, f"{captions.name}:{number}")
    return errors


def check_support(support):
    if not support.is_file():
        return [f"지원 페이지가 없습니다: {support}"]
    parts = support.parts
    label = "/".join(parts[parts.index("support"):]) if "support" in parts else support.name
    return banned_word_errors(support.read_text(encoding="utf-8"), label)


def main(argv=None):
    parser = argparse.ArgumentParser(description="스토어 메타데이터·캡션·지원 페이지 문구 검사")
    parser.add_argument("--metadata", type=Path, default=ROOT / "fastlane/metadata")
    parser.add_argument(
        "--captions",
        type=Path,
        nargs="+",
        default=[ROOT / "scripts/store-captions.tsv", ROOT / "scripts/store-captions.en-US.tsv"],
    )
    parser.add_argument(
        "--support",
        type=Path,
        nargs="+",
        default=[ROOT / "site/support/index.html", ROOT / "site/support/en/index.html"],
    )
    args = parser.parse_args(argv)

    errors = check_metadata(args.metadata)
    for captions in args.captions:
        errors += check_captions(captions)
    for support in args.support:
        errors += check_support(support)
    if errors:
        for error in errors:
            print(f"FAIL 스토어 메타데이터: {error}", file=sys.stderr)
        return 1
    print("OK 스토어 메타데이터")
    return 0


if __name__ == "__main__":
    sys.exit(main())
