"""check-localization.py 테스트. make test-scripts 가 실행한다(macOS 도구 불필요)."""

import contextlib
import importlib.util
import io
import json
import shutil
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
REPO = SCRIPTS.parent

spec = importlib.util.spec_from_file_location("check_localization", SCRIPTS / "check-localization.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

DS_SOURCES = "Projects/Shared/DesignSystem/Sources"
DS_CATALOG = "Projects/Shared/DesignSystem/Resources/Localizable.xcstrings"


def unit(value, state="translated"):
    return {"stringUnit": {"state": state, "value": value}}


def entry(ko, en, **extra):
    return {"localizations": {"ko": unit(ko), "en": unit(en)}, **extra}


class TempRepo:
    """대상 표의 네 모듈 폴더를 가진 임시 레포 + DerivedData."""

    def __init__(self, test):
        self.root = Path(tempfile.mkdtemp(prefix="check-l10n-"))
        test.addCleanup(shutil.rmtree, self.root)
        self.derived = self.root / "DD"
        for target, sources, _catalog in checker.TARGETS:
            (self.root / sources).mkdir(parents=True, exist_ok=True)
            if target != "DesignSystem":
                # 다른 대상은 문구 없는 파일 하나와 빈 stringsdata 로 "산출물 있음" 상태.
                self.source(f"{sources}/Empty.swift", "let x = 1\n")
                self.stringsdata(target, f"{sources}/Empty.swift", [])

    def source(self, rel, text):
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def stringsdata(self, target, source_rel, keys, name=None, table="Localizable"):
        folder = (
            self.derived / "Build/Intermediates.noindex/P.build/Debug-iphonesimulator" / f"{target}.build"
            / "Objects-normal/arm64"
        )
        folder.mkdir(parents=True, exist_ok=True)
        stem = name or Path(source_rel).stem
        data = {
            "source": str(self.root / source_rel),
            "tables": {table: [{"comment": "", "key": k, "location": {"startingLine": 1, "startingColumn": 1}} for k in keys]}
            if keys
            else {},
            "version": 1,
        }
        (folder / f"{stem}.stringsdata").write_text(json.dumps(data), encoding="utf-8")

    def catalog(self, strings, source_language="ko", rel=DS_CATALOG):
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps({"sourceLanguage": source_language, "strings": strings, "version": "1.0"}), encoding="utf-8")

    def ds(self, code, keys, strings, source_language="ko"):
        """DesignSystem 에 파일 하나·그 키·카탈로그를 두고 실행 결과를 돌려준다."""
        self.source(f"{DS_SOURCES}/View.swift", code)
        self.stringsdata("DesignSystem", f"{DS_SOURCES}/View.swift", keys)
        self.catalog(strings, source_language)
        return self.run()

    def run(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = checker.main(["--derived-data", str(self.derived), "--root", str(self.root)])
        return code, out.getvalue()


class JudgeTests(unittest.TestCase):
    """토큰화·판정만 본다(파일 하나를 check_source 로)."""

    def judge(self, code):
        tmp = Path(tempfile.mkdtemp(prefix="check-l10n-judge-"))
        self.addCleanup(shutil.rmtree, tmp)
        path = tmp / "A.swift"
        path.write_text(code, encoding="utf-8")
        failures = []
        keys, markers = checker.check_source(str(tmp), str(path), failures.append)
        return failures, keys, markers

    def assertPass(self, code, keys=None):
        failures, found, _ = self.judge(code)
        self.assertEqual(failures, [], code)
        if keys is not None:
            self.assertEqual(len(found), keys, code)

    def assertFail(self, code, message, line=None):
        failures, _, _ = self.judge(code)
        self.assertTrue(failures, f"FAIL 이어야 함: {code}")
        self.assertTrue(any(message in f for f in failures), f"{message!r} 없음: {failures}")
        if line is not None:
            self.assertTrue(any(f.startswith(f"A.swift:{line} ") for f in failures), failures)

    # 토큰화 ① ~ ⑧

    def test_comments_are_ignored(self):
        self.assertPass('// 한글\n/// 한글 문서\n/* 한글 */\n/* /* 중첩 */ 한글 */\nlet x = 1\n')

    def test_comment_markers_inside_strings_are_not_comments(self):
        self.assertPass('Text("a // 가", bundle: .module)\n', keys=1)
        self.assertFail('let s = "/*"; let t = "가"\n', "번역 경로 밖의 한국어 문자열", line=1)

    def test_escaped_quote(self):
        self.assertPass('Text("가 \\"인용\\" 나", bundle: .module)\n', keys=1)

    def test_raw_string(self):
        self.assertFail('let s = #"가 "따옴표" \\(x)"#\n', "번역 경로 밖의 한국어 문자열")
        self.assertPass('Text(#"가"#, bundle: .module)\n', keys=1)

    def test_multiline_string(self):
        self.assertPass('let s = String(localized: """\n가 "인용"\n""", bundle: .module)\n', keys=1)

    def test_nested_interpolation(self):
        self.assertPass('Text("\\(n)장 \\(f(")"))", bundle: .module)\n', keys=1)

    def test_unterminated_constructs_fail(self):
        self.assertFail('let s = "가\n', "토큰화 실패: 끝나지 않은 문자열", line=1)
        self.assertFail('let x = 1\n/* 열림\n', "토큰화 실패: 끝나지 않은 블록 주석", line=2)
        self.assertFail('let s = "\\(f(x"\n', "토큰화 실패")

    def test_jamo_only_is_hangul(self):
        self.assertFail('let s = "ㅋㅋ"\n', "번역 경로 밖의 한국어 문자열")

    # 판정 ⑨ ~ ⑳

    def test_text_without_bundle_fails(self):
        self.assertFail('Text("가")\n', "bundle: .module 없음", line=1)

    def test_bundle_must_be_module(self):
        for bundle in ("bundle: .main", "bundle: Bundle.main", "bundle: Bundle.module", "bundle: b"):
            self.assertFail(f'Text("가", {bundle})\n', "bundle: .module 없음")
        self.assertPass('Text("가", bundle:.module)\n', keys=1)
        self.assertPass('Text(\n  "가",\n  bundle:\n    .module\n)\n', keys=1)

    def test_string_localized(self):
        self.assertPass('let s = String(localized: "가", bundle: .module)\n', keys=1)
        self.assertFail('let s = String("가")\n', "허용하지 않는 인자 라벨")
        self.assertFail('let s = String(localized: "가")\n', "bundle: .module 없음")

    def test_attributed_string_localized(self):
        self.assertPass('let s = AttributedString(localized: "가", bundle: .module)\n', keys=1)

    def test_other_localization_types_fail(self):
        self.assertFail('let r = LocalizedStringResource("가")\n', "허용하지 않는 호출 LocalizedStringResource")
        self.assertFail('let k = LocalizedStringKey("가")\n', "허용하지 않는 호출 LocalizedStringKey")

    def test_literal_must_be_direct_argument(self):
        self.assertFail('Text(verbatim: "가")\n', "허용하지 않는 인자 라벨 verbatim")
        self.assertFail('Text(c ? "가" : "나", bundle: .module)\n', "리터럴이 직접 인자가 아님")
        self.assertFail('Text("가" + x, bundle: .module)\n', "리터럴이 직접 인자가 아님")

    def test_wrapped_in_swiftui_controls(self):
        self.assertPass('Button(String(localized: "가", bundle: .module)) {}\n', keys=1)
        self.assertPass('Label(String(localized: "가", bundle: .module), systemImage: "x")\n', keys=1)
        self.assertFail('Button("가") {}\n', "허용하지 않는 호출 Button")

    def test_outer_bundle_does_not_count(self):
        self.assertFail('Foo(Text("가"), bundle: .module)\n', "bundle: .module 없음")

    def test_literal_outside_calls_fails(self):
        for code in ('let a = ["가"]\n', 'let f = { "가" }\n', 'var x: String { "가" }\n', 'func f(t: String = "가") {}\n'):
            failures, _, _ = self.judge(code)
            self.assertTrue(failures, code)
        self.assertFail('var x: String { "가" }\n', "번역 경로 밖의 한국어 문자열")
        self.assertFail('func f(t: String = "가") {}\n', "허용하지 않는 호출 f(")

    def test_macros_and_attributes_fail(self):
        self.assertFail('#Preview("가") {}\n', "허용하지 않는 호출")
        self.assertFail('@X("가") var y = 1\n', "허용하지 않는 호출")

    def test_hangul_inside_interpolation(self):
        self.assertFail('Text("\\(c ? "가" : "나")", bundle: .module)\n', "보간 안의 한국어 문자열")
        self.assertPass('Text("\\(String(localized: "개", bundle: .module))")\n', keys=1)

    def test_markers(self):
        self.assertPass('let s = "가" // l10n-ignore: 대조 값\n')
        self.assertPass('// l10n-ignore: 대조 값\nlet s = "가"\n')
        self.assertFail('// l10n-ignore: 대조 값\n\nlet s = "가"\n', "번역 경로 밖의 한국어 문자열", line=3)
        self.assertFail('let s = "가" // l10n-ignore:\n', "이유 없는 l10n-ignore")
        self.assertFail('// l10n-ignore:\nlet x = 1\n', "이유 없는 l10n-ignore", line=1)
        self.assertFail('let s = "가 // l10n-ignore: 이유"\n', "번역 경로 밖의 한국어 문자열")
        # 윗줄에 코드가 있으면 그 줄의 마커일 뿐이다.
        self.assertFail('let a = 1 // l10n-ignore: 이유\nlet s = "가"\n', "번역 경로 밖의 한국어 문자열", line=2)
        _, _, markers = self.judge('let s = "가" // l10n-ignore: 대조 값\n')
        self.assertEqual(markers, 1)

    def test_comment_argument(self):
        # ㉗ 번역자 주석은 키 호출 조건을 만족할 때만 통과한다.
        self.assertPass('Text("가", bundle: .module, comment: "설명 가")\n', keys=1)
        self.assertFail('Text(x, comment: "가")\n', "bundle: .module 없음")


class CheckLocalizationTests(unittest.TestCase):
    def setUp(self):
        self.repo = TempRepo(self)

    def assertFails(self, result, message):
        code, out = result
        self.assertEqual(code, 1, out)
        self.assertIn(message, out)

    # ㉑ stringsdata 0개

    def test_no_stringsdata_fails(self):
        code, out = TempRepo(self).run()
        self.assertEqual(code, 1)
        self.assertIn("DesignSystem 빌드 산출물이 없습니다", out)
        self.repo.source(f"{DS_SOURCES}/View.swift", "let x = 1\n")
        shutil.rmtree(self.repo.derived)
        code, out = self.repo.run()
        self.assertEqual(out.count("빌드 산출물이 없습니다"), 4)

    # ㉒ 키 리터럴 ↔ 컴파일러 키

    def test_compiler_key_match(self):
        code = 'Text("\\(n)장", bundle: .module)\n'
        strings = {"%lld장": {"localizations": {"ko": unit("%lld장"), "en": {
            "variations": {"plural": {"one": unit("%lld photo"), "other": unit("%lld photos")}}}}}}
        self.assertEqual(self.repo.ds(code, ["%lld장"], strings)[0], 0)
        strings = {"%@장": entry("%@장", "%@ photos")}
        self.assertEqual(self.repo.ds(code, ["%@장"], strings)[0], 0)

    def test_compiler_key_missing_fails(self):
        self.assertFails(
            self.repo.ds('Text("가", bundle: .module)\n', ["나"], {"나": entry("나", "B")}),
            f"{DS_SOURCES}/View.swift:1 컴파일러가 이 문구를 키로 뽑지 않음",
        )

    def test_escapes_and_percent(self):
        code = 'Text("가\\n100% \\(n)", bundle: .module)\n'
        key = "가\n100%% %lld"
        self.assertEqual(self.repo.ds(code, [key], {key: entry(key, "A\n100%% %lld")})[0], 0)

    def test_same_key_from_other_file_does_not_count(self):
        self.repo.source(f"{DS_SOURCES}/Other.swift", 'Text("가", bundle: .module)\n')
        self.repo.stringsdata("DesignSystem", f"{DS_SOURCES}/Other.swift", ["가"])
        self.assertFails(
            self.repo.ds('Text("가", bundle: .module)\n', [], {"가": entry("가", "A")}),
            f"{DS_SOURCES}/View.swift:1 컴파일러가 이 문구를 키로 뽑지 않음",
        )

    def test_multiline_literal_needs_file_keys(self):
        code = 'let s = String(localized: """\n가\n""", bundle: .module)\n'
        self.assertEqual(self.repo.ds(code, ["가"], {"가": entry("가", "A")})[0], 0)
        self.assertFails(self.repo.ds(code, [], {}), "컴파일러가 이 파일에서 키를 뽑지 않음")

    # ㉓ 대상 밖 source

    def test_stringsdata_outside_target_ignored(self):
        self.repo.source("Projects/Shared/Core/Sources/C.swift", "let x = 1\n")
        self.repo.stringsdata("DesignSystem", "Projects/Shared/Core/Sources/C.swift", ["코어"], name="C")
        self.repo.stringsdata("DesignSystem", f"{DS_SOURCES}/Gone.swift", ["사라짐"], name="Gone")
        self.assertEqual(self.repo.ds("let x = 1\n", [], {})[0], 0)

    # ㉔ 카탈로그

    def test_catalog_missing_key(self):
        self.assertFails(self.repo.ds('Text("가", bundle: .module)\n', ["가"], {}), '"가" 카탈로그에 없음')

    def test_catalog_missing_language(self):
        strings = {"가": {"localizations": {"ko": unit("가")}}}
        self.assertFails(self.repo.ds('Text("가", bundle: .module)\n', ["가"], strings), '"가" en 값 없음')
        strings = {"가": {"localizations": {"en": unit("A")}}}
        self.assertFails(self.repo.ds('Text("가", bundle: .module)\n', ["가"], strings), '"가" ko 값 없음')

    def test_catalog_untranslated_state(self):
        strings = {"가": {"localizations": {"ko": unit("가"), "en": unit("A", state="new")}}}
        self.assertFails(self.repo.ds('Text("가", bundle: .module)\n', ["가"], strings), "번역되지 않음")
        strings = {"가": {"localizations": {"ko": unit("가"), "en": unit(" ")}}}
        self.assertFails(self.repo.ds('Text("가", bundle: .module)\n', ["가"], strings), "번역되지 않음")

    def test_plural_requires_other(self):
        strings = {"%lld장": {"localizations": {"ko": unit("%lld장"), "en": {
            "variations": {"plural": {"one": unit("%lld photo")}}}}}}
        self.assertFails(
            self.repo.ds('Text("\\(n)장", bundle: .module)\n', ["%lld장"], strings), "en 복수형에 other 없음"
        )

    def test_substitutions(self):
        key = "%@, %lld개"
        en = {
            "stringUnit": {"state": "translated", "value": "%1$@, %#@count@"},
            "substitutions": {"count": {"argNum": 2, "formatSpecifier": "lld", "variations": {
                "plural": {"one": unit("%arg item"), "other": unit("%arg items")}}}},
        }
        strings = {key: {"localizations": {"ko": unit(key), "en": en}}}
        code = 'Text("\\(t), \\(n)개", bundle: .module)\n'
        self.assertEqual(self.repo.ds(code, [key], strings)[0], 0)
        del en["substitutions"]["count"]["variations"]["plural"]["other"]
        self.assertFails(self.repo.ds(code, [key], strings), "대치 count 복수형에 other 없음")
        en["substitutions"]["count"]["variations"]["plural"]["other"] = unit("%arg 항목")
        self.assertFails(self.repo.ds(code, [key], strings), "en 값에 한국어")

    def test_specifier_mismatch(self):
        strings = {"%lld장": entry("%lld장", "%@ photos")}
        self.assertFails(
            self.repo.ds('Text("\\(n)장", bundle: .module)\n', ["%lld장"], strings), "형식 지정자가 키와 다름"
        )

    def test_positional_specifiers_normalized_and_percent_ignored(self):
        key = "%@에서 %lld장 100%%"
        strings = {key: entry(key, "%2$lld photos from %1$@ 100%%")}
        code = 'Text("\\(a)에서 \\(n)장 100%", bundle: .module)\n'
        self.assertEqual(self.repo.ds(code, [key], strings)[0], 0)

    def test_stale_key_and_manual_exception(self):
        strings = {"가": entry("가", "A"), "낡음": entry("낡음", "Old")}
        self.assertFails(self.repo.ds('Text("가", bundle: .module)\n', ["가"], strings), '"낡음" 낡은 키')
        strings["낡음"]["extractionState"] = "manual"
        self.assertEqual(self.repo.ds('Text("가", bundle: .module)\n', ["가"], strings)[0], 0)

    def test_key_without_letters_is_optional_but_not_stale(self):
        # 보간만 있는 키("%@ ~ %@")는 항목이 없어도 되고, 있으면 낡은 키가 아니다.
        code = 'Text("\\(a) ~ \\(b)", bundle: .module)\n'
        self.assertEqual(self.repo.ds(code, ["%@ ~ %@"], {})[0], 0)
        strings = {"%@ ~ %@": entry("%@ ~ %@", "%1$@ – %2$@")}
        self.assertEqual(self.repo.ds(code, ["%@ ~ %@"], strings)[0], 0)

    def test_source_language_must_be_ko(self):
        self.assertFails(
            self.repo.ds('Text("가", bundle: .module)\n', ["가"], {"가": entry("가", "A")}, source_language="en"),
            "sourceLanguage 가 ko 가 아님",
        )

    def test_en_value_with_hangul_fails(self):
        # en 값을 ko 와 같게 둔 경우.
        self.assertFails(
            self.repo.ds('Text("가", bundle: .module)\n', ["가"], {"가": entry("가", "가")}), '"가" en 값에 한국어'
        )
        strings = {"%lld장": {"localizations": {"ko": unit("%lld장"), "en": {
            "variations": {"plural": {"one": unit("%lld photo"), "other": unit("%lld장")}}}}}}
        self.assertFails(
            self.repo.ds('Text("\\(n)장", bundle: .module)\n', ["%lld장"], strings), "en 값에 한국어 (en.plural.other)"
        )

    def test_other_table_fails(self):
        self.repo.source(f"{DS_SOURCES}/View.swift", 'let x = 1\n')
        self.repo.stringsdata("DesignSystem", f"{DS_SOURCES}/View.swift", ["가"], table="Other")
        self.repo.catalog({})
        self.assertFails(self.repo.run(), "Localizable 이 아닌 테이블 Other")

    # ㉕ 성공 출력

    def test_success_output(self):
        code = 'Text("가", bundle: .module)\nlet s = "나" // l10n-ignore: 대조 값\n'
        result = self.repo.ds(code, ["가"], {"가": entry("가", "A")})
        self.assertEqual(result, (0, "OK 현지화 4개 모듈, 키 1개, 키 리터럴 1개, 마커 1개\n"))

    def test_failures_report_file_and_line(self):
        code = 'let a = 1\nText("가")\n'
        self.assertFails(self.repo.ds(code, ["가"], {"가": entry("가", "A")}), f"FAIL {DS_SOURCES}/View.swift:2 bundle: .module 없음")

    # ㉘ 표 밖 카탈로그

    def test_catalog_outside_table_fails(self):
        self.repo.catalog({}, rel="Projects/Features/SampleRecorder/Resources/Localizable.xcstrings")
        self.assertFails(self.repo.ds("let x = 1\n", [], {}), "검사 대상 표에 없는 카탈로그")


class RepositoryTests(unittest.TestCase):
    def test_repository_sources_tokenize(self):
        # ㉖ 파서가 레포의 실제 Swift 코드에서 어긋나지 않는다. 검사 대상(TARGETS) 소스만 본다:
        # 그 밖의 모듈은 검사가 읽지 않으므로, 그곳 문법 때문에 상관없는 PR 의 test-scripts 가 깨지지 않게 한다.
        failures = []
        paths = sorted(path for _, sources, _ in checker.TARGETS for path in (REPO / sources).glob("**/*.swift"))
        self.assertTrue(paths)
        for path in paths:
            try:
                checker.tokenize(path.read_text(encoding="utf-8"))
            except checker.TokenizeError as error:
                failures.append(f"{path.relative_to(REPO)}:{error.line} {error.kind}")
        self.assertEqual(failures, [])


if __name__ == "__main__":
    unittest.main()
