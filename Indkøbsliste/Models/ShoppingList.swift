//
//  ShoppingList.swift
//  Indkøbsliste
//

import Foundation
import Combine

struct ShoppingListItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var price: Double?
    var imageURLString: String?
    var barcode: String?
    var isChecked: Bool = false
    var quantity: Int = 1
    var addedAt: Date = Date()

    static let quantityRange = 1...99
}

extension ShoppingListItem {

    /// Decodes lists saved before quantities existed, treating a missing
    /// quantity as one item.
    init(from decoder: Decoder) throws {
        enum Keys: String, CodingKey {
            case id, name, price, imageURLString, barcode, isChecked, quantity, addedAt
        }
        let container = try decoder.container(keyedBy: Keys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        price = try container.decodeIfPresent(Double.self, forKey: .price)
        imageURLString = try container.decodeIfPresent(String.self, forKey: .imageURLString)
        barcode = try container.decodeIfPresent(String.self, forKey: .barcode)
        isChecked = try container.decodeIfPresent(Bool.self, forKey: .isChecked) ?? false
        quantity = max(1, try container.decodeIfPresent(Int.self, forKey: .quantity) ?? 1)
        addedAt = try container.decodeIfPresent(Date.self, forKey: .addedAt) ?? Date()
    }
}

@MainActor
final class ShoppingListStore: ObservableObject {

    @Published private(set) var items: [ShoppingListItem] = []

    private static var fileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("shopping-list.json")
    }

    init() {
        load()
    }

    func add(_ item: ShoppingListItem) {
        items.insert(item, at: 0)
        save()
    }

    func toggle(_ item: ShoppingListItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isChecked.toggle()
        save()
    }

    func setQuantity(_ quantity: Int, for item: ShoppingListItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let clamped = min(max(quantity, ShoppingListItem.quantityRange.lowerBound),
                          ShoppingListItem.quantityRange.upperBound)
        guard items[index].quantity != clamped else { return }
        items[index].quantity = clamped
        save()
    }

    func remove(at offsets: IndexSet, in section: [ShoppingListItem]) {
        let ids = Set(offsets.map { section[$0].id })
        items.removeAll { ids.contains($0.id) }
        save()
    }

    func clearChecked() {
        items.removeAll { $0.isChecked }
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: Self.fileURL),
              let loaded = try? JSONDecoder().decode([ShoppingListItem].self, from: data) else { return }
        items = loaded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }
}

enum PriceFormatter {

    private static let formatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "da_DK")
        return formatter
    }()

    static func danishKrone(_ value: Double) -> String {
        let text = formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        return text + " kr."
    }
}