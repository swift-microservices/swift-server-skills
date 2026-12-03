package import PostgresMigrations

/// Every migration of Loans' database, in applied order. Append only.
package enum LoansMigrations {
    package static func all(serviceRole: String, internalRole: String) -> [any DatabaseMigration] {
        let grantServiceRolePrivileges = GrantServiceRolePrivileges(role: serviceRole)
        let grantInternalRolePrivileges = GrantInternalRolePrivileges(role: internalRole)
        let createLoansTable = CreateLoansTable()
        let createLoansRLSPolicy = CreateLoansRLSPolicy(internalRole: internalRole)
        return [grantServiceRolePrivileges, grantInternalRolePrivileges, createLoansTable, createLoansRLSPolicy]
    }
}
