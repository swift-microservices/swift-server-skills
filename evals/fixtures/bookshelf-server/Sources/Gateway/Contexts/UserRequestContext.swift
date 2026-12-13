package import BookshelfCore
package import Hummingbird

/// A signed-in caller, as the user their token names.
package struct UserRequestContext: ChildRequestContext {
    package var coreContext: CoreRequestContextStorage
    package let identity: UserIdentity

    package init(context: IdentityRequestContext) throws {
        guard let identity = context.identity else {
            throw HTTPError(.unauthorized, message: "Authentication is required.")
        }
        self.coreContext = context.coreContext
        self.identity = identity
    }
}
