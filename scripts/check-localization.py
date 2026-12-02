#!/usr/bin/env python3
"""현지화 빠짐 검사 (docs/ARCHITECTURE.md §2 빌드 설정, docs/CONVENTIONS.md §1).

`make test` 가 테스트 빌드 뒤에 부른다: python3 -I scripts/check-localization.py --derived-data build/DerivedData
외부 도구 없이 표준 라이브러리만 쓴다(xcrun 등을 부르지 않는다). 그래서 로컬·CI 가 같은 코드로 돈다.

검사 대상은 아래 TARGETS 표의 모듈뿐이다. Core(OCR 대조 값·한국 고유명사, 문구 없음)·Clients·SampleRecorder·App·Example 은
보지 않는다. 대상 모듈의 규칙:
1. 소스의 한글 문자열 리터럴은 모두 `Text("…", bundle: .module)`·`String(localized: "…", bundle: .module)`·
   `AttributedString(localized: "…", bundle: .module)` 의 키 인자(또는 같은 호출의 `comment:`)로 직접 들어가야 한다.
   Swift 소스를 직접 토큰화해 리터럴을 감싼 가장 안쪽 호출을 본다. 문구가 아닌 한글은 그 줄(또는 바로 윗줄 단독)에
   `// l10n-ignore: <이유>` 를 단다.
2. 컴파일러가 낸 정확한 키(빌드 설정 SWIFT_EMIT_LOC_STRINGS=YES 의 `.stringsdata`)와 대조한다: 위 키 리터럴마다 같은
   파일의 컴파일러 키가 있어야 하고(낡은 빌드·키가 아닌 호출을 잡는다), 글자 든 키마다 모듈 카탈로그
   (`Resources/Localizable.xcstrings`, sourceLanguage ko)에 ko·en 이 모두 번역됨 상태로 있어야 한다(형식 지정자 같음,
   en 값에 한글 없음). 카탈로그에만 있는 키는 낡은 키다(extractionState manual 은 예외).
3. 빌드 산출물이 없으면(대상 하나라도 stringsdata 0개) 통과시키지 않는다.

한계: 맨 정규식 리터럴 `/…/` 은 지원하지 않고, 여러 줄 리터럴은 컴파일러 키 대조(2의 앞부분)를 건너뛴다. `#if` 의 비활성
분기도 모두 검사한다.
"""

import argparse
import glob
import json
import os
import plistlib
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (모듈 = 빌드 타깃 이름, 소스 폴더, 카탈로그). 단일 출처: 문구를 가진 모듈을 더하면 여기에 더한다.
TARGETS = [
    ("LibraryFeature", "Projects/Features/Library/Sources", "Projects/Features/Library/Resources/Localizable.xcstrings"),
    (
        "OnboardingFeature",
        "Projects/Features/Onboarding/Sources",
        "Projects/Features/Onboarding/Resources/Localizable.xcstrings",
    ),
    (
        "ExpiryWidgetFeature",
        "Projects/Features/ExpiryWidget/Sources",
        "Projects/Features/ExpiryWidget/Resources/Localizable.xcstrings",
    ),
    ("DesignSystem", "Projects/Shared/DesignSystem/Sources", "Projects/Shared/DesignSystem/Resources/Localizable.xcstrings"),
]

LANGUAGES = ("ko", "en")
SOURCE_LANGUAGE = "ko"
ALLOWED_CALLS = {"Text": None, "String": "localized", "AttributedString": "localized"}

HANGUL = re.compile("[가-힣ᄀ-ᇿ㄰-㆏ꥠ-꥿ힰ-퟿]")
MARKER = re.compile(r"^//\s*l10n-ignore:\s*\S")
SPEC_BODY = r"[-+ #0]*\d*(?:\.\d+)?(hh|h|ll|l|q|z|t|j|L)?([@dDiuUxXoOfFeEgGaAcCsSp])"
SPEC = re.compile(r"%%|%(?:\d+\$)?" + SPEC_BODY)
SPEC_PATTERN = r"%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|z|t|j|L)?[@dDiuUxXoOfFeEgGaAcCsSp]"
SUBSTITUTION = re.compile(r"%(?:\d+\$)?#@([A-Za-z0-9_]+)@")


# ---------------------------------------------------------------- 토큰화


class TokenizeError(Exception):
    def __init__(self, line, kind):
        super().__init__(f"{line}: {kind}")
        self.line = line
        self.kind = kind


class Tok:
    """kind: ident·punct(`( ) [ ] { } , : .`)·op·hash(`#이름`)·at(`@이름`)·str."""

    __slots__ = ("kind", "value", "line", "multiline", "fragments", "interps", "hashes")

    def __init__(self, kind, value, line):
        self.kind = kind
        self.value = value
        self.line = line
        self.multiline = False
        self.fragments = []
        self.interps = []
        self.hashes = 0

    def __repr__(self):
        return f"Tok({self.kind},{self.value!r},{self.line})"


def _is_ident_char(c):
    return c.isalnum() or c in "_$"


class Lexer:
    def __init__(self, text):
        self.text = text
        self.i = 0
        self.line = 1
        self.n = len(text)
        # 줄 번호 → 그 줄의 줄 주석들. 코드 토큰이 있는 줄 집합(마커가 홀로 있는 줄인지 판정).
        self.comments = {}
        self.code_lines = set()

    def peek(self, k=0):
        j = self.i + k
        return self.text[j] if j < self.n else ""

    def advance(self, count=1):
        for _ in range(count):
            if self.i < self.n and self.text[self.i] == "\n":
                self.line += 1
            self.i += 1

    def tokenize(self):
        return self.lex_code(interpolation=False)

    def lex_code(self, interpolation):
        tokens = []
        depth = 1
        start_line = self.line
        text = self.text
        while self.i < self.n:
            c = text[self.i]
            if c in " \t\r\n":
                self.advance()
                continue
            if text.startswith("//", self.i):
                end = text.find("\n", self.i)
                end = self.n if end == -1 else end
                self.comments.setdefault(self.line, []).append(text[self.i : end])
                self.i = end
                continue
            if text.startswith("/*", self.i):
                self.skip_block_comment()
                continue
            line = self.line
            if c == "#":
                j = self.i
                while j < self.n and text[j] == "#":
                    j += 1
                hashes = j - self.i
                if j < self.n and text[j] == '"':
                    self.code_lines.add(line)
                    self.advance(hashes)
                    tokens.append(self.lex_string(hashes))
                    continue
                if j < self.n and text[j] == "/":
                    self.skip_regex(hashes)
                    continue
                if hashes == 1 and j < self.n and _is_ident_char(text[j]):
                    self.advance()
                    name = self.read_ident()
                    tokens.append(Tok("hash", name, line))
                    self.code_lines.add(line)
                    continue
                self.advance(hashes)
                tokens.append(Tok("op", "#" * hashes, line))
                self.code_lines.add(line)
                continue
            self.code_lines.add(line)
            if c == '"':
                tokens.append(self.lex_string(0))
                continue
            if c == "@" and _is_ident_char(self.peek(1)):
                self.advance()
                tokens.append(Tok("at", self.read_ident(), line))
                continue
            if c == "`":
                end = text.find("`", self.i + 1)
                if end == -1 or "\n" in text[self.i : end]:
                    raise TokenizeError(line, "끝나지 않은 ` 이름")
                tokens.append(Tok("ident", text[self.i + 1 : end], line))
                self.advance(end + 1 - self.i)
                continue
            if _is_ident_char(c):
                tokens.append(Tok("ident", self.read_ident(), line))
                continue
            if c in "()[]{},:.":
                if interpolation and c == "(":
                    depth += 1
                elif interpolation and c == ")":
                    depth -= 1
                    if depth == 0:
                        self.advance()
                        return tokens
                tokens.append(Tok("punct", c, line))
                self.advance()
                continue
            # 그 밖의 연산자 글자는 이어진 만큼 하나로.
            j = self.i
            while j < self.n and not (
                text[j].isspace() or _is_ident_char(text[j]) or text[j] in '()[]{},:."#`@'
            ):
                if text.startswith("//", j) or text.startswith("/*", j):
                    break
                j += 1
            if j == self.i:
                j += 1
            tokens.append(Tok("op", text[self.i : j], line))
            self.advance(j - self.i)
        if interpolation:
            raise TokenizeError(start_line, "끝나지 않은 보간")
        return tokens

    def read_ident(self):
        j = self.i
        while j < self.n and _is_ident_char(self.text[j]):
            j += 1
        value = self.text[self.i : j]
        self.advance(j - self.i)
        return value

    def skip_block_comment(self):
        start = self.line
        depth = 0
        while self.i < self.n:
            if self.text.startswith("/*", self.i):
                depth += 1
                self.advance(2)
            elif self.text.startswith("*/", self.i):
                depth -= 1
                self.advance(2)
                if depth == 0:
                    return
            else:
                self.advance()
        raise TokenizeError(start, "끝나지 않은 블록 주석")

    def skip_regex(self, hashes):
        start = self.line
        self.advance(hashes + 1)
        close = "/" + "#" * hashes
        end = self.text.find(close, self.i)
        if end == -1:
            raise TokenizeError(start, "끝나지 않은 정규식 리터럴")
        self.advance(end + len(close) - self.i)

    def lex_string(self, hashes):
        text = self.text
        tok = Tok("str", None, self.line)
        tok.hashes = hashes
        if text.startswith('"""', self.i):
            tok.multiline = True
            self.advance(3)
            close = '"""' + "#" * hashes
        else:
            self.advance(1)
            close = '"' + "#" * hashes
        escape = "\\" + "#" * hashes
        fragment = []
        while True:
            if self.i >= self.n:
                raise TokenizeError(tok.line, "끝나지 않은 문자열")
            if text.startswith(close, self.i):
                self.advance(len(close))
                break
            c = text[self.i]
            if c == "\n" and not tok.multiline:
                raise TokenizeError(tok.line, "끝나지 않은 문자열")
            if text.startswith(escape, self.i):
                after = self.i + len(escape)
                nxt = text[after] if after < self.n else ""
                if nxt == "(":
                    tok.fragments.append("".join(fragment))
                    fragment = []
                    self.advance(len(escape) + 1)
                    tok.interps.append(self.lex_code(interpolation=True))
                    continue
                if nxt == "":
                    raise TokenizeError(tok.line, "끝나지 않은 문자열")
                fragment.append(text[self.i : after + 1])
                self.advance(len(escape) + 1)
                continue
            fragment.append(c)
            self.advance()
        tok.fragments.append("".join(fragment))
        return tok


def tokenize(text):
    lexer = Lexer(text)
    tokens = lexer.tokenize()
    return tokens, lexer.comments, lexer.code_lines


# ---------------------------------------------------------------- 판정


def has_hangul(text):
    return bool(HANGUL.search(text))


def literal_has_hangul(tok):
    return any(has_hangul(fragment) for fragment in tok.fragments)


def matching_close(tokens, open_index):
    pairs = {"(": ")", "[": "]", "{": "}"}
    depth = 0
    for k in range(open_index, len(tokens)):
        t = tokens[k]
        if t.kind != "punct":
            continue
        if t.value in pairs:
            depth += 1
        elif t.value in (")", "]", "}"):
            depth -= 1
            if depth == 0:
                return k
    return len(tokens)


def split_args(tokens, open_index, close_index):
    """호출 괄호 안 최상위 인자: [(시작, 끝)] (끝은 포함 안 함)."""
    args = []
    depth = 0
    start = open_index + 1
    for k in range(open_index + 1, close_index):
        t = tokens[k]
        if t.kind == "punct":
            if t.value in "([{":
                depth += 1
            elif t.value in ")]}":
                depth -= 1
            elif t.value == "," and depth == 0:
                args.append((start, k))
                start = k + 1
    args.append((start, close_index))
    return [a for a in args if a[1] > a[0]]


def arg_label(tokens, start, end):
    if end - start >= 2 and tokens[start].kind == "ident" and tokens[start + 1].kind == "punct" and tokens[start + 1].value == ":":
        return tokens[start].value, start + 2
    return None, start


def bundle_is_module(tokens, args):
    for start, end in args:
        label, value_start = arg_label(tokens, start, end)
        if label != "bundle":
            continue
        value = [(t.kind, t.value) for t in tokens[value_start:end]]
        return value == [("punct", "."), ("ident", "module")]
    return False


def judge(tokens, frame, on_literal, on_fail):
    """토큰 목록을 훑으며 한글 리터럴마다 판정한다. frame = 이 목록을 감싼 틀('top' 또는 'interp(')."""
    stack = []  # 열린 괄호의 토큰 위치
    for index, tok in enumerate(tokens):
        if tok.kind == "punct" and tok.value in "([{":
            stack.append(index)
        elif tok.kind == "punct" and tok.value in ")]}":
            if stack:
                stack.pop()
        elif tok.kind == "str":
            if literal_has_hangul(tok):
                judge_literal(tokens, index, stack, frame, on_literal, on_fail)
            for inner in tok.interps:
                judge(inner, "interp(", on_literal, on_fail)


def judge_literal(tokens, index, stack, frame, on_literal, on_fail):
    tok = tokens[index]
    if on_literal(tok, "marker"):
        return
    if not stack:
        if frame == "interp(":
            on_fail(tok, "보간 안의 한국어 문자열: 바깥 키에 들어가지 않는다(String(localized:) 로 따로 감싼다)")
        else:
            on_fail(tok, "번역 경로 밖의 한국어 문자열")
        return
    open_index = stack[-1]
    if tokens[open_index].value != "(":
        on_fail(tok, "번역 경로 밖의 한국어 문자열")
        return
    callee = tokens[open_index - 1] if open_index > 0 else None
    before = tokens[open_index - 2] if open_index > 1 else None
    if callee is None or callee.kind != "ident" or (before is not None and before.kind in ("hash", "at")):
        on_fail(tok, "허용하지 않는 호출: Text·String(localized:)·AttributedString(localized:) 만")
        return
    if callee.value not in ALLOWED_CALLS:
        on_fail(tok, f"허용하지 않는 호출 {callee.value}(…): Text·String(localized:)·AttributedString(localized:) 만")
        return
    close_index = matching_close(tokens, open_index)
    args = split_args(tokens, open_index, close_index)
    arg = next((a for a in args if a[0] <= index < a[1]), None)
    if arg is None:
        on_fail(tok, "리터럴이 직접 인자가 아님")
        return
    label, value_start = arg_label(tokens, *arg)
    if not (value_start == index and arg[1] == index + 1):
        on_fail(tok, "리터럴이 직접 인자가 아님")
        return
    is_key = label == ALLOWED_CALLS[callee.value]
    if not is_key and label != "comment":
        on_fail(tok, f"허용하지 않는 인자 라벨 {label or '(없음)'}: {callee.value} 의 키 인자가 아님")
        return
    if not bundle_is_module(tokens, args):
        on_fail(tok, "bundle: .module 없음")
        return
    if is_key:
        on_literal(tok, "key")


# ---------------------------------------------------------------- 문자열 해석


ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "0": "\0", "\\": "\\", '"': '"', "'": "'"}


def unescape(fragment, hashes):
    escape = "\\" + "#" * hashes
    out = []
    i = 0
    while i < len(fragment):
        if fragment.startswith(escape, i) and i + len(escape) < len(fragment):
            c = fragment[i + len(escape)]
            j = i + len(escape) + 1
            if c == "u" and fragment.startswith("{", j):
                end = fragment.find("}", j)
                if end != -1:
                    out.append(chr(int(fragment[j + 1 : end], 16)))
                    i = end + 1
                    continue
            out.append(ESCAPES.get(c, c))
            i = j
            continue
        out.append(fragment[i])
        i += 1
    return "".join(out)


def literal_key_regex(tok):
    parts = [re.escape(unescape(f, tok.hashes).replace("%", "%%")) for f in tok.fragments]
    return re.compile(SPEC_PATTERN.join(parts))


def specifiers(text):
    """형식 지정자 다중집합(위치·폭·플래그는 떼고 길이 수식어 + 변환 글자). `%%` 는 세지 않는다."""
    found = []
    for m in SPEC.finditer(text):
        if m.group(0) == "%%":
            continue
        found.append("%" + (m.group(1) or "") + m.group(2))
    return sorted(found)


def strip_specifiers(text):
    return SPEC.sub("", text)


def has_letters(key):
    return any(c.isalpha() for c in strip_specifiers(key))


# ---------------------------------------------------------------- 카탈로그


def leaf_units(localization, path):
    """(경로, stringUnit, 대치표) 목록. 복수형·기기별 변형은 펼친다."""
    units = []
    if "stringUnit" in localization:
        units.append((path, localization["stringUnit"]))
    for kind, cases in (localization.get("variations") or {}).items():
        for case, sub in cases.items():
            units.extend(leaf_units(sub, f"{path}.{kind}.{case}"))
    return units


def check_localization_value(rel, key, language, localization, key_specs, fail):
    units = leaf_units(localization, language)
    if not units:
        fail(f"{rel} \"{key}\" {language} 값 없음")
        return
    variations = localization.get("variations") or {}
    if "plural" in variations and "other" not in variations["plural"]:
        fail(f"{rel} \"{key}\" {language} 복수형에 other 없음")
    substitutions = localization.get("substitutions") or {}
    for name, sub in substitutions.items():
        plural = (sub.get("variations") or {}).get("plural")
        if plural is not None and "other" not in plural:
            fail(f"{rel} \"{key}\" {language} 대치 {name} 복수형에 other 없음")
        for path, unit in leaf_units(sub, f"{language}.{name}"):
            check_unit(rel, key, language, path, unit, fail)
    for path, unit in units:
        if not check_unit(rel, key, language, path, unit, fail):
            continue
        value = unit["value"]
        missing = [n for n in SUBSTITUTION.findall(value) if n not in substitutions]
        if missing:
            fail(f"{rel} \"{key}\" {path} 정의되지 않은 대치 {', '.join(missing)}")
            continue
        expanded = SUBSTITUTION.sub(
            lambda m: "%" + str(substitutions[m.group(1)].get("formatSpecifier", "@")), value
        )
        if specifiers(expanded) != key_specs:
            fail(f"{rel} \"{key}\" {path} 형식 지정자가 키와 다름 ({' '.join(specifiers(expanded)) or '없음'} ≠ {' '.join(key_specs) or '없음'})")


def check_unit(rel, key, language, path, unit, fail):
    value = unit.get("value")
    if unit.get("state") != "translated" or not isinstance(value, str) or not value.strip():
        fail(f"{rel} \"{key}\" {path} 번역되지 않음(state translated·비지 않은 값 필요)")
        return False
    if language == "en" and has_hangul(value):
        fail(f"{rel} \"{key}\" en 값에 한국어 ({path})")
        return False
    return True


def check_catalog(rel, catalog, compiler_keys, fail):
    if catalog.get("sourceLanguage") != SOURCE_LANGUAGE:
        fail(f"{rel} sourceLanguage 가 {SOURCE_LANGUAGE} 가 아님")
    strings = catalog.get("strings") or {}
    required = sorted(k for k in compiler_keys if has_letters(k))
    for key in required:
        entry = strings.get(key)
        if entry is None:
            fail(f"{rel} \"{key}\" 카탈로그에 없음")
            continue
        key_specs = specifiers(key)
        localizations = entry.get("localizations") or {}
        for language in LANGUAGES:
            if language not in localizations:
                fail(f"{rel} \"{key}\" {language} 값 없음")
                continue
            check_localization_value(rel, key, language, localizations[language], key_specs, fail)
    for key, entry in strings.items():
        if key not in compiler_keys and entry.get("extractionState") != "manual":
            fail(f"{rel} \"{key}\" 낡은 키: 코드에서 쓰지 않음(빌드가 오래됐으면 다시 빌드)")
    return len(required)


# ---------------------------------------------------------------- stringsdata


def load_stringsdata(path):
    with open(path, "rb") as f:
        data = f.read()
    try:
        return json.loads(data)
    except ValueError:
        return plistlib.loads(data)


def read_compiler_keys(derived_data, target, source_dir):
    """대상 소스 폴더 안의 존재하는 파일에서 나온 stringsdata 만: ({실제 경로: set(키)}, 파일 수)."""
    pattern = os.path.join(
        derived_data, "Build", "Intermediates.noindex", "*.build", "*", f"{target}.build", "Objects-normal", "*", "*.stringsdata"
    )
    source_root = os.path.realpath(source_dir) + os.sep
    by_file = {}
    count = 0
    for path in glob.glob(pattern):
        try:
            data = load_stringsdata(path)
        except Exception:  # noqa: BLE001 - 읽지 못한 산출물은 실패로 알린다
            raise SystemExit(f"FAIL {path} stringsdata 를 읽지 못함")
        source = data.get("source")
        if not isinstance(source, str):
            continue
        real = os.path.realpath(source)
        if not real.startswith(source_root) or not os.path.isfile(real):
            continue
        count += 1
        keys = by_file.setdefault(real, set())
        for table, entries in (data.get("tables") or {}).items():
            for entry in entries:
                if table != "Localizable":
                    keys.add(("__table__", table, entry.get("key")))
                else:
                    keys.add(entry.get("key"))
    return by_file, count


# ---------------------------------------------------------------- 실행


def swift_files(source_dir):
    found = []
    for base, _dirs, files in os.walk(source_dir):
        for name in files:
            if name.endswith(".swift"):
                found.append(os.path.join(base, name))
    return sorted(found)


def check_source(root, path, fail):
    """한 파일을 판정: (키 리터럴 목록, 쓴 마커 수)."""
    rel = os.path.relpath(path, root)
    with open(path, encoding="utf-8") as f:
        text = f.read()
    try:
        tokens, comments, code_lines = tokenize(text)
    except TokenizeError as error:
        fail(f"{rel}:{error.line} 토큰화 실패: {error.kind}")
        return [], 0

    markers = set()
    for line, texts in comments.items():
        for comment in texts:
            if "l10n-ignore" not in comment:
                continue
            if MARKER.match(comment):
                markers.add(line)
            else:
                fail(f"{rel}:{line} 이유 없는 l10n-ignore")

    used_markers = set()
    keys = []

    def on_literal(tok, kind):
        if kind == "marker":
            if tok.line in markers:
                used_markers.add(tok.line)
                return True
            above = tok.line - 1
            if above in markers and above not in code_lines:
                used_markers.add(above)
                return True
            return False
        keys.append(tok)
        return True

    def on_fail(tok, message):
        fail(f"{rel}:{tok.line} {message}")

    judge(tokens, "top", on_literal, on_fail)
    return keys, len(used_markers)


def run(root, derived_data):
    failures = []
    fail = failures.append
    table_catalogs = {os.path.normpath(catalog) for _t, _s, catalog in TARGETS}
    for path in sorted(glob.glob(os.path.join(root, "Projects", "**", "Resources", "Localizable.xcstrings"), recursive=True)):
        rel = os.path.normpath(os.path.relpath(path, root))
        if rel not in table_catalogs:
            fail(f"{rel} 검사 대상 표에 없는 카탈로그 (scripts/check-localization.py TARGETS)")

    total_keys = 0
    total_literals = 0
    total_markers = 0
    for target, source_rel, catalog_rel in TARGETS:
        source_dir = os.path.join(root, source_rel)
        by_file, count = read_compiler_keys(derived_data, target, source_dir)
        if count == 0:
            fail(f"{target} 빌드 산출물이 없습니다(stringsdata 0개): make build 먼저 ({derived_data})")
        for path in swift_files(source_dir):
            literals, marker_count = check_source(root, path, fail)
            total_markers += marker_count
            total_literals += len(literals)
            if count == 0:
                continue
            rel = os.path.relpath(path, root)
            file_keys = by_file.get(os.path.realpath(path))
            for tok in literals:
                if tok.multiline:
                    if not file_keys:
                        fail(f"{rel}:{tok.line} 컴파일러가 이 파일에서 키를 뽑지 않음(빌드가 오래됐거나 현지화 키로 쓰이지 않는 호출)")
                    continue
                regex = literal_key_regex(tok)
                if not any(isinstance(k, str) and regex.fullmatch(k) for k in (file_keys or ())):
                    fail(f"{rel}:{tok.line} 컴파일러가 이 문구를 키로 뽑지 않음(빌드가 오래됐거나 현지화 키로 쓰이지 않는 호출)")
        compiler_keys = set()
        for path, keys in by_file.items():
            for key in keys:
                if isinstance(key, tuple):
                    if has_letters(key[2] or ""):
                        fail(f"{os.path.relpath(path, root)} \"{key[2]}\" Localizable 이 아닌 테이블 {key[1]}")
                    continue
                compiler_keys.add(key)
        catalog_path = os.path.join(root, catalog_rel)
        if not os.path.isfile(catalog_path):
            if any(has_letters(k) for k in compiler_keys):
                fail(f"{catalog_rel} 카탈로그 없음")
            continue
        try:
            with open(catalog_path, encoding="utf-8") as f:
                catalog = json.load(f)
        except ValueError as error:
            fail(f"{catalog_rel} JSON 을 읽지 못함: {error}")
            continue
        if count:
            total_keys += check_catalog(catalog_rel, catalog, compiler_keys, fail)
    return failures, (len(TARGETS), total_keys, total_literals, total_markers)


def main(argv=None):
    parser = argparse.ArgumentParser(description="현지화 빠짐 검사")
    parser.add_argument("--derived-data", required=True, help="make build·test 의 DerivedData (build/DerivedData)")
    parser.add_argument("--root", default=ROOT, help="레포 루트 (테스트용)")
    args = parser.parse_args(argv)
    root = os.path.abspath(args.root)
    derived_data = os.path.abspath(os.path.join(root, args.derived_data)) if not os.path.isabs(args.derived_data) else args.derived_data
    failures, (modules, keys, literals, markers) = run(root, derived_data)
    if failures:
        for line in failures:
            print(f"FAIL {line}")
        return 1
    print(f"OK 현지화 {modules}개 모듈, 키 {keys}개, 키 리터럴 {literals}개, 마커 {markers}개")
    return 0


if __name__ == "__main__":
    sys.exit(main())
