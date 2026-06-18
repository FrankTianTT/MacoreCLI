import Testing
@testable import MacoreServices

@Suite struct MacoreServicesSmokeTests {
    @Test func servicesCanBeInitialized() {
        let ocr = VisionOCRService()
        #expect(true) // smoke test: init succeeds
    }
}
