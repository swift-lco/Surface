import Foundation
import Testing

@main
enum SurfaceTestCLI {
    static func main() async {
        let suites = [
            NavigationGrammarTests.suite,
            BindingMapTests.suite,
            ListControlTests.suite,
            QuestionTests.suite,
            InterpreterTests.suite,
            QuestionStateTests.suite,
            TreeStateTests.suite,
            ElementTests.suite,
        ]
        #if canImport(SwiftUI)
        let platformSuites = [SwiftUITests.suite]
        #else
        let platformSuites: [TestSuite] = []
        #endif
        await TestCLI.run { @Sendable _ in suites + platformSuites }
    }
}
