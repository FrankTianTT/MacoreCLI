import Testing
@testable import MacoreCLI

@Suite struct MacoreCLISmokeTests {
    @Test func cliModuleCanBeImported() {
        #expect(true) // smoke test: module imports correctly
    }
}
