import BookshelfCore
package import Hummingbird

/// Binds the signed-in user to the request's task, where the database reads them.
package struct UserIdentityMiddleware: RouterMiddleware {
    package init() {}

    package func handle(
        _ request: Request,
        context: UserRequestContext,
        next: @concurrent (Request, UserRequestContext) async throws -> Response
    ) async throws -> Response {
        try await withUserIdentity(context.identity) {
            try await next(request, context)
        }
    }
}
