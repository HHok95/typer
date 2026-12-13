#if os(Linux)
/// Linux XCTest has no activity runner. The fixture loop only needs the name and the block.
enum XCTContext {
    static func runActivity<T>(named name: String, block: (Any) throws -> T) rethrows -> T {
        try block(name)
    }
}
#endif
