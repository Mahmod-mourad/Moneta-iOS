import Foundation
import MonetaNetworking

struct AnnotationDTO: Decodable, Sendable {
    let transactionId: String
    let note: String
    let tags: [String]
    let category: String?
    let version: Int

    var copy: ServerAnnotation {
        ServerAnnotation(annotation: Annotation(note: note, tags: tags, category: category), version: version)
    }
}

struct AnnotationChangesDTO: Decodable, Sendable {
    let items: [AnnotationDTO]
    let cursor: String
    let hasMore: Bool
}

/// Only the fields that change. A category of null is sent as null: it means "the bank's one".
struct AnnotationChangeDTO: Encodable, Equatable, Sendable {
    let note: String?
    let tags: [String]?
    let category: String??

    init(from old: Annotation, to new: Annotation) {
        note = old.note == new.note ? nil : new.note
        tags = old.tags == new.tags ? nil : new.tags
        category = old.category == new.category ? nil : .some(new.category)
    }

    private enum CodingKeys: CodingKey { case note, tags, category }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(note, forKey: .note)
        try container.encodeIfPresent(tags, forKey: .tags)
        if let category { try container.encode(category, forKey: .category) }
    }
}

enum AnnotationEndpoints {
    static func changes(since cursor: String?) -> Endpoint<AnnotationChangesDTO> {
        .get("/changes", query: cursor.map { [URLQueryItem(name: "since", value: $0)] } ?? [])
    }

    static func edit(
        _ transactionID: String, from server: ServerAnnotation, to new: Annotation
    ) -> Endpoint<AnnotationDTO> {
        var endpoint = Endpoint<AnnotationDTO>(method: .patch, path: "/transactions/\(transactionID)")
        endpoint.body = AnnotationChangeDTO(from: server.annotation, to: new)
        endpoint.headers = ["If-Match": "\"\(server.version)\""]
        return endpoint
    }
}
