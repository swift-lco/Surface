/// A test reached a state its assertions cannot express.
struct Unexpected: Error {
    let what: String

    init(
        _ what: String
    ) {
        self.what = what
    }
}
