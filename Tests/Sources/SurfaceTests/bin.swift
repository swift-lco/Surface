import Foundation
import Testing

@main
enum SurfaceTestCLI {
    static func main() async {
        let output = ClosureTestTextOutput { text in
            FileHandle.standardOutput.write(Data(text.utf8))
        }
        let reporter = PlainTextTestReporter(
            verbose: CommandLine.arguments.contains("--verbose"),
            output: output
        )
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
        var failed = false

        for suite in suites + platformSuites {
            let result = await TestRunner.run(suite, sink: reporter)
            failed = failed || result.isFailure
        }

        Foundation.exit(failed ? 1 : 0)
    }
}
