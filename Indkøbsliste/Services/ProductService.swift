//
//  ProductService.swift
//  Indkøbsliste
//

import Foundation

/// A product returned by Salling Group's product search API (Bilka, Føtex, Netto).
struct SallingProduct: Identifiable, Equatable, Codable {

    let productId: String?
    let displayName: String
    let productDescription: String?
    let price: Double?
    let imageNames: [String]?

    var id: String { productId ?? displayName }
    var imageURL: URL? { imageNames?.first.flatMap(URL.init(string:)) }

    private enum CodingKeys: String, CodingKey {
        case productId
        case displayName
        case productDescription = "description"
        case price
        case images
    }

    init(productId: String?, displayName: String, productDescription: String?, price: Double?, imageNames: [String]?) {
        self.productId = productId
        self.displayName = displayName
        self.productDescription = productDescription
        self.price = price
        self.imageNames = imageNames
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        productId = try container.decodeIfPresent(String.self, forKey: .productId)
        displayName = (try container.decodeIfPresent(String.self, forKey: .displayName)) ?? "Unknown product"
        productDescription = try container.decodeIfPresent(String.self, forKey: .productDescription)
        price = try container.decodeIfPresent(Double.self, forKey: .price)
        imageNames = try container.decodeIfPresent([String].self, forKey: .images)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(productId, forKey: .productId)
        try container.encode(displayName, forKey: .displayName)
        try container.encodeIfPresent(productDescription, forKey: .productDescription)
        try container.encodeIfPresent(price, forKey: .price)
        try container.encodeIfPresent(imageNames, forKey: .images)
    }
}

/// Looks up products through Salling Group's public product search API.
final class ProductService {

    static let shared = ProductService()
    private init() {}

    static let apiKeyName = "SALLING_GROUP_API_KEY"

    enum LookupError: LocalizedError {
        case missingKey
        case requestFailed(Int)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .missingKey:
                return "Add your free Salling Group API key (Settings) to look up products."
            case .requestFailed(let code):
                return "The supermarket service answered with error \(code)."
            case .invalidResponse:
                return "Could not read the product data."
            }
        }
    }

    /// Searches products by name or barcode (EAN) number.
    func search(query: String) async throws -> [SallingProduct] {
        guard let key = ApiKeyManager.shared.get(key: Self.apiKeyName), !key.isEmpty else {
            throw LookupError.missingKey
        }

        var components = URLComponents(string: "https://api.sallinggroup.com/v2/products/search")!
        components.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "per_page", value: "20")
        ]
        guard let url = components.url else { throw LookupError.invalidResponse }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw LookupError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw LookupError.requestFailed(http.statusCode) }

        return try JSONDecoder().decode([SallingProduct].self, from: data)
    }
}