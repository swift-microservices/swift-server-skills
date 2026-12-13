/// What a user may do: `user` acts on their own account, and `admin` on everyone's.
package struct UserRole: RawRepresentable, Hashable, Codable, Sendable {
    package let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    package static let user = UserRole(rawValue: "user")
    package static let admin = UserRole(rawValue: "admin")
}
