import Core
import Testing

/// 미국 택배사 송장번호 규칙. OCR 줄과 번호는 지어낸 값이다(실제 송장번호가 아니다, docs/CONVENTIONS.md §3).
struct CaptureInfoExtractorEnglishTests {
  @Test(
    "미국 택배사·tracking 줄의 번호 형식을 송장번호로 읽는다",
    arguments: [
      ("UPS 1Z999AA10123456784", "1Z999AA10123456784"),
      ("UPS Tracking: 1Z 999 AA1 01 2345 6784", "1Z 999 AA1 01 2345 6784"),
      ("FedEx 7489 1234 5678", "7489 1234 5678"),
      ("FedEx Ground 123456789012345", "123456789012345"),
      ("USPS 9400 1000 0000 0000 0000 00", "9400 1000 0000 0000 0000 00"),
      ("USPS Tracking # 92001000000000000000", "92001000000000000000"),
      ("Tracking number: 7489 1234 5678 (2 items)", "7489 1234 5678"),
      ("Tracking 7489 1234 5678 12 items", "7489 1234 5678"),
    ]
  )
  func readsEnglishTrackingNumber(_ text: String, _ expected: String) {
    let info = CaptureInfoExtractor.extract(from: [line(text)])

    #expect(info.trackingNumbers == [CapturedText(text: expected, lineIndex: 0)])
    #expect(info.accountNumbers.isEmpty)
  }

  @Test("라벨 아래 줄의 미국 송장번호를 읽는다")
  func readsEnglishTrackingNumberOnNextLine() {
    let info = CaptureInfoExtractor.extract(from: [line("UPS Tracking Number"), line("1Z999AA10123456784")])

    #expect(info.trackingNumbers == [CapturedText(text: "1Z999AA10123456784", lineIndex: 1)])
  }

  @Test(
    "미국 택배사 이름은 낱말 전체로만 찾는다",
    arguments: [
      "Backups 7489 1234 5678", "groups 9400 1000 0000 0000 0000 00", "2 cups 123456789012345",
      "Block Pop-ups 7489 1234 5678", "Free pick-ups: 123456789012345",
    ]
  )
  func ignoresCarrierNameInsideWord(_ text: String) {
    #expect(CaptureInfoExtractor.extract(from: [line(text)]).trackingNumbers.isEmpty)
  }

  @Test(
    "미국 송장 줄의 전화번호·다른 자릿수·영문자와 붙은 번호는 읽지 않는다",
    arguments: [
      "UPS Store (415) 555-1234",
      "FedEx 415-555-1234",
      "Call FedEx 1-800-463-3339",
      "UPS Support 1-800-742-5877",
      "USPS 1234 5678",
      "UPS 1Z999AA1012345678",
      "Order A7489 1234 5678 via FedEx",
    ]
  )
  func ignoresOtherNumbersOnEnglishTrackingLine(_ text: String) {
    #expect(CaptureInfoExtractor.extract(from: [line(text)]).trackingNumbers.isEmpty)
  }

  @Test("하이픈으로 이은 낱말 속 ups 줄 아래의 번호는 송장번호가 아니다")
  func ignoresNumberBelowHyphenatedUps() {
    #expect(CaptureInfoExtractor.extract(from: [line("Block Pop-ups"), line("7489 1234 5678")]).trackingNumbers.isEmpty)
  }

  @Test("한국 송장 줄은 띄어 쓴 숫자를 잇지 않는다(기존 규칙 그대로)")
  func keepsKoreanRuleForSpacedDigits() {
    #expect(CaptureInfoExtractor.extract(from: [line("운송장 7489 1234 5678")]).trackingNumbers.isEmpty)
  }
}

private func line(_ text: String) -> RecognizedTextLine {
  RecognizedTextLine(text: text, confidence: 0.9, boundingBox: .zero)
}
