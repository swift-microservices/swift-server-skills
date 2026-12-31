import Configuration

extension Dictionary where Key == AbsoluteConfigKey, Value == ConfigValue {
    static var defaults: [AbsoluteConfigKey: ConfigValue] {
        return [
            "http.server.host": "0.0.0.0",
            "http.server.port": 8080,
            "jwt.publicKeyPath": "/run/secrets/jwt-public",
            "postgres.app.port": 5432,
            "postgres.app.database": "bookshelf",
            "postgres.app.user": "bookshelf_app",
            "postgres.app.tls.mode": "require",
            "loans.maximumActiveLoans": 5,
            "loans.loanPeriodSeconds": 1_814_400,
        ]
    }
}
