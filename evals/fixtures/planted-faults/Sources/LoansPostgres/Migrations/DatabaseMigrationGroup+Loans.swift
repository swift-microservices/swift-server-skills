package import PostgresMigrations

extension DatabaseMigrationGroup {
    /// Loans' migrations, applied apart from every other module's.
    package static var loans: DatabaseMigrationGroup { DatabaseMigrationGroup("loans") }
}
