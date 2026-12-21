/// The profile as the server sends it. It never leaves the Data layer.
struct UserDTO: Decodable, Sendable, Equatable {
    let id: String
    let email: String
    let displayName: String
    /// A calendar day such as `2023-03-14`, with no time and no time zone.
    let memberSince: String
}
