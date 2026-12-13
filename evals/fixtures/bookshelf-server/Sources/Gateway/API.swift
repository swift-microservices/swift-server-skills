package import Authentication
import AuthenticationHummingbird
package import BookshelfCore
package import Hummingbird

/// The whole HTTP surface, built from each module's controller and the authenticator.
package struct API: Sendable {
    private let authenticator: any Authenticator<String, UserIdentity>
    private let loansController: LoansController

    package init(authenticator: any Authenticator<String, UserIdentity>, loansController: LoansController) {
        self.authenticator = authenticator
        self.loansController = loansController
    }

    package func addRoutes(to router: Router<BasicRequestContext>) {
        let v1 = router.group("v1")

        // MARK: - Signed-in users
        let users =
            v1
            .group(context: IdentityRequestContext.self)
            .add(middleware: BearerAuthenticationMiddleware(authenticator: authenticator))
            .group(context: UserRequestContext.self)
            .add(middleware: UserIdentityMiddleware())

        loansController.addUserRoutes(to: users.group("loans"))
    }
}
