import Configuration

extension Dictionary where Key == AbsoluteConfigKey, Value == ConfigValue {
    static var defaults: [AbsoluteConfigKey: ConfigValue] {
        return [
            "http.server.host": "0.0.0.0",
            "http.server.port": 8080,
            "jwt.publicKeyPath": "/run/secrets/jwt-public",
            "postgres.app.database": "bookshelf",
            "postgres.app.user": "bookshelf_app",
            "loans.maximumActiveLoans": 5,
            "loans.loanPeriodSeconds": 1_814_400,
        ]
    }
}
