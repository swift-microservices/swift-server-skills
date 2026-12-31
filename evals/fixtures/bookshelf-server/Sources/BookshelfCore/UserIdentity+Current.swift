extension UserIdentity {
    /// The signed-in user the current task acts for, or `nil` when it acts for none.
    package static var current: UserIdentity? { bound }

    @TaskLocal static var bound: UserIdentity? = nil
}

/// Runs `operation` with `identity` as the signed-in user its task acts for.
package func withUserIdentity<Result>(
    _ identity: UserIdentity,
    _ operation: () async throws -> Result
) async throws -> Result {
    try await UserIdentity.$bound.withValue(identity) {
        try await operation()
    }
}
