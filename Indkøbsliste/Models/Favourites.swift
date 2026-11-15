//
//  Favourites.swift
//  Indkøbsliste
//

import Foundation
import Combine

struct FavouriteProduct: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var price: Double?
    var imageURLString: String?
    var barcode: String?
    var lastAddedAt: Date = Date()
    var timesAdded: Int = 1

    /// A stable identity for a product: its barcode when it has one, so that
    /// scans and searches of the same item collapse into one favourite.
    static func key(name: String, barcode: String?) -> String {
        if let barcode, !barcode.trimmingCharacters(in: .whitespaces).isEmpty {
            return "barcode:\(barcode.trimmingCharacters(in: .whitespaces))"
        }
        return "name:\(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())"
    }

    var listItem: ShoppingListItem {
        ShoppingListItem(
            name: name,
            price: price,
            imageURLString: imageURLString,
            barcode: barcode
        )
    }
}

@MainActor
final class FavouritesStore: ObservableObject {

    @Published private(set) var items: [FavouriteProduct] = []

    private static var fileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("favourites.json")
    }

    init() {
        load()
    }

    /// Remembers a product every time it is put on the list, keeping the most
    /// recently added one at the top.
    func record(_ item: ShoppingListItem) {
        let key = FavouriteProduct.key(name: item.name, barcode: item.barcode)

        if let index = items.firstIndex(where: { $0.id == key }) {
            var favourite = items[index]
            favourite.name = item.name
            if let price = item.price {
                favourite.price = price
            }
            if let imageURLString = item.imageURLString {
                favourite.imageURLString = imageURLString
            }
            if let barcode = item.barcode {
                favourite.barcode = barcode
            }
            favourite.lastAddedAt = Date()
            favourite.timesAdded += 1
            items.remove(at: index)
            items.insert(favourite, at: 0)
        } else {
            items.insert(
                FavouriteProduct(
                    id: key,
                    name: item.name,
                    price: item.price,
                    imageURLString: item.imageURLString,
                    barcode: item.barcode
                ),
                at: 0
            )
        }

        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: Self.fileURL),
              let loaded = try? JSONDecoder().decode([FavouriteProduct].self, from: data) else { return }
        items = loaded.sorted { $0.lastAddedAt > $1.lastAddedAt }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }
}
