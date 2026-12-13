// swift-tools-version: 6.4

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "bookshelf-server",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "bookshelf", targets: ["Bookshelf"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-log.git", from: "1.15.0"),
        .package(url: "https://github.com/swift-microservices/swift-persistence.git", from: "1.0.0"),
        .package(url: "https://github.com/swift-microservices/swift-persistence-postgres.git", from: "1.2.0"),
        .package(url: "https://github.com/grpc/grpc-swift-nio-transport.git", from: "2.13.3"),
        .package(url: "https://github.com/apple/swift-temporal-sdk.git", from: "1.5.0"),
        .package(url: "https://github.com/swift-microservices/swift-operation-context.git", from: "1.0.0"),
        .package(url: "https://github.com/vapor/postgres-nio.git", from: "1.33.2"),
        .package(url: "https://github.com/hummingbird-project/postgres-migrations.git", from: "1.2.0"),
        .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.29.0", traits: ["ConfigurationSupport"]),
        .package(url: "https://github.com/hummingbird-project/hummingbird-auth.git", from: "2.5.0"),
        .package(url: "https://github.com/swift-microservices/swift-authentication.git", from: "1.0.0"),
        .package(url: "https://github.com/swift-microservices/swift-authentication-hummingbird.git", from: "1.0.0"),
        .package(url: "https://github.com/swift-microservices/swift-authentication-jwt.git", from: "1.3.0"),
        .package(url: "https://github.com/vapor/jwt-kit.git", from: "5.7.1"),
        .package(url: "https://github.com/apple/swift-openapi-generator.git", from: "1.14.4"),
        .package(url: "https://github.com/apple/swift-openapi-runtime.git", from: "1.13.4", traits: []),
        .package(url: "https://github.com/apple/swift-async-algorithms.git", from: "1.1.7"),
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
        .package(url: "https://github.com/apple/swift-configuration.git", from: "1.5.2", traits: []),
        .package(url: "https://github.com/swift-server/swift-service-lifecycle.git", from: "2.12.0"),
    ],
    targets: [
        // MARK: - Shared
        .target(
            name: "BookshelfCore",
            dependencies: [
                .product(name: "OperationContext", package: "swift-operation-context")
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "BookshelfJWT",
            dependencies: [
                "BookshelfCore",
                .product(name: "Authentication", package: "swift-authentication"),
                .product(name: "AuthenticationJWT", package: "swift-authentication-jwt"),
                .product(name: "JWTKit", package: "jwt-kit"),
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "BookshelfPostgres",
            dependencies: [
                "BookshelfCore",
                .product(name: "OperationContext", package: "swift-operation-context"),
                .product(name: "Persistence", package: "swift-persistence"),
                .product(name: "PersistencePostgres", package: "swift-persistence-postgres"),
                .product(name: "PostgresNIO", package: "postgres-nio"),
            ],
            swiftSettings: swiftSettings
        ),

        // MARK: - Users
        .target(
            name: "UsersCore",
            dependencies: [
                "BookshelfCore"
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "Users",
            dependencies: [
                "BookshelfCore",
                "UsersCore",
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Persistence", package: "swift-persistence"),
            ],
            swiftSettings: swiftSettings
        ),

        // MARK: - Loans
        .target(
            name: "LoansCore",
            dependencies: [
                "BookshelfCore"
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "Loans",
            dependencies: [
                "BookshelfCore",
                "LoansCore",
                "Users",
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Persistence", package: "swift-persistence"),
                .product(name: "Temporal", package: "swift-temporal-sdk"),
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "LoansPostgres",
            dependencies: [
                "BookshelfCore",
                "BookshelfPostgres",
                "Loans",
                "LoansCore",
                .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "PersistencePostgres", package: "swift-persistence-postgres"),
                .product(name: "PostgresMigrations", package: "postgres-migrations"),
                .product(name: "PostgresNIO", package: "postgres-nio"),
            ],
            swiftSettings: swiftSettings
        ),

        // MARK: - HTTP API
        .target(
            name: "Gateway",
            dependencies: [
                "BookshelfCore",
                "LoansCore",
                .product(name: "Authentication", package: "swift-authentication"),
                .product(name: "AuthenticationHummingbird", package: "swift-authentication-hummingbird"),
                .product(name: "Hummingbird", package: "hummingbird"),
                .product(name: "HummingbirdAuth", package: "hummingbird-auth"),
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OperationContext", package: "swift-operation-context"),
            ],
            swiftSettings: swiftSettings,
            plugins: [
                .plugin(name: "OpenAPIGenerator", package: "swift-openapi-generator")
            ]
        ),

        // MARK: - Executable
        .executableTarget(
            name: "Bookshelf",
            dependencies: [
                "BookshelfCore",
                "BookshelfJWT",
                "BookshelfPostgres",
                "Gateway",
                "Loans",
                "LoansPostgres",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "AuthenticationJWT", package: "swift-authentication-jwt"),
                .product(name: "Configuration", package: "swift-configuration"),
                .product(name: "Hummingbird", package: "hummingbird"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "PersistencePostgres", package: "swift-persistence-postgres"),
                .product(name: "PostgresNIO", package: "postgres-nio"),
                .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
                .product(name: "GRPCNIOTransportHTTP2", package: "grpc-swift-nio-transport"),
                .product(name: "Temporal", package: "swift-temporal-sdk"),
                .product(name: "UnixSignals", package: "swift-service-lifecycle"),
            ],
            swiftSettings: swiftSettings
        ),

        // MARK: - Tests
        .testTarget(
            name: "LoansTests",
            dependencies: [
                "BookshelfCore",
                "Loans",
                "LoansCore",
                .product(name: "Persistence", package: "swift-persistence"),
            ],
            swiftSettings: swiftSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
