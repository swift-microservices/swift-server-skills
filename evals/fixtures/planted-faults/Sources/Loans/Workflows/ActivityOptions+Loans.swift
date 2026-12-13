import Temporal

extension ActivityOptions {
    /// An email: retried for a few minutes, then the run fails.
    static let email = ActivityOptions(
        startToCloseTimeout: .seconds(30),
        retryPolicy: RetryPolicy(initialInterval: .seconds(1), backoffCoefficient: 2, maximumInterval: .seconds(60), maximumAttempts: 10)
    )
}
