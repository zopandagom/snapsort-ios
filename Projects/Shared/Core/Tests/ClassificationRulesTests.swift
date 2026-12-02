import Testing
@testable import Core

struct ClassificationRulesTests {
  /// 대조 전에 OCR 텍스트를 정규화하므로, 공백이나 대문자가 든 키워드는 어떤 텍스트에도 걸리지 않는다.
  @Test("키워드는 정규화한 형태로 적는다", arguments: ClassificationRules.informationRules)
  func keywordsAreNormalized(rule: ClassificationRules.InformationRule) {
    for keyword in rule.keywords {
      #expect(ClassificationRules.normalize(keyword) == keyword, "\(rule.category) 키워드 \"\(keyword)\"")
    }
  }

  /// 한 키워드가 같은 규칙의 다른 키워드를 품으면 그 낱말 하나가 둘로 세져 기준 개수를 혼자 채운다.
  @Test("한 규칙의 키워드는 서로를 품지 않는다", arguments: ClassificationRules.informationRules)
  func keywordsDoNotContainEachOther(rule: ClassificationRules.InformationRule) {
    for keyword in rule.keywords {
      for other in rule.keywords where other != keyword {
        #expect(!keyword.contains(other), "\(rule.category) 키워드 \"\(keyword)\" 가 \"\(other)\" 를 품는다")
      }
    }
  }
}
