/// What `GetAccountUseCase` may reach.
package protocol GetAccountUseCaseScope: Sendable {
    var userRepository: any UserRepository { get }
}
