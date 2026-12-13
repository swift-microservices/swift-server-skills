import BookshelfCore
package import Hummingbird
import OperationContext

/// Binds the signed-in user to the request's task, where the database reads them.
package struct UserIdentityMiddleware: RouterMiddleware {
    package init() {}

    package func handle(
        _ request: Request,
        context: UserRequestContext,
        next: @concurrent (Request, UserRequestContext) async throws -> Response
    ) async throws -> Response {
        var operationContext = OperationContext.current
        operationContext.userIdentity = context.identity
        return try await OperationContext.withContext(operationContext) {
            try await next(request, context)
        }
    }
}
