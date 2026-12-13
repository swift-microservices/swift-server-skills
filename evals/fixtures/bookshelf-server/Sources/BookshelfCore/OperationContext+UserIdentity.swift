package import OperationContext

/// The key `OperationContext.userIdentity` is stored under.
package enum UserIdentityKey: OperationContextKey {
    package typealias Value = UserIdentity
}

extension OperationContext {
    /// The signed-in user the current task acts for.
    package var userIdentity: UserIdentity? {
        get { self[UserIdentityKey.self] }
        set { self[UserIdentityKey.self] = newValue }
    }
}
