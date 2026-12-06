/// Dotted-number ordering for versions that come from a registry rather than a
/// forge tag (NuGet today). Not for matching tags: that is `VersionMatcher`.
enum VersionOrdering {
    /// Components compare as numbers (`1.10.0` is newer than `1.9.0`), a missing
    /// trailing component counts as zero (`1.4` equals `1.4.0`), and a component
    /// that is not a number compares as text.
    static func isNewer(_ candidate: String, than baseline: String) -> Bool {
        let lhs = candidate.split(separator: ".")
        let rhs = baseline.split(separator: ".")
        for index in 0..<max(lhs.count, rhs.count) {
            let left = index < lhs.count ? String(lhs[index]) : "0"
            let right = index < rhs.count ? String(rhs[index]) : "0"
            if let leftNumber = Int(left), let rightNumber = Int(right) {
                if leftNumber != rightNumber { return leftNumber > rightNumber }
            } else if left != right {
                return left > right
            }
        }
        return false
    }

    /// SemVer marks a prerelease with a hyphen (`1.5.0-beta.1`).
    static func isPrerelease(_ version: String) -> Bool {
        version.contains("-")
    }
}
