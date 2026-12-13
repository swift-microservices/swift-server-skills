package import LoansCore
package import PostgresNIO

/// Decodes a loan's status from its raw value; statements bind `rawValue`.
extension LoanStatus: PostgresDecodable {}
