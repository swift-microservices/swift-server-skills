package import BookshelfCore
package import Hummingbird
import HummingbirdAuth

/// Where the bearer middleware puts the user a verified token names.
package struct IdentityRequestContext: ChildRequestContext, AuthRequestContext {
    package var coreContext: CoreRequestContextStorage
    package var identity: UserIdentity?

    package init(context: BasicRequestContext) throws {
        self.coreContext = context.coreContext
        self.identity = nil
    }
}
