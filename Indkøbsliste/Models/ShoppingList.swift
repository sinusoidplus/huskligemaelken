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

struct ShoppingList: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var items: [ShoppingListItem] = []
    var createdAt: Date = Date()

    /// The list as plain text, ready to paste into a message.
    var shareText: String {
        var lines = [name]

        let toBuy = items.filter { !$0.isChecked }
        let picked = items.filter { $0.isChecked }

        if items.isEmpty {
            lines.append("")
            lines.append("The list is empty.")
            return lines.joined(separator: "\n")
        }

        if !toBuy.isEmpty {
            lines.append("")
            lines.append("To buy:")
            lines.append(contentsOf: toBuy.map(Self.line(for:)))
        }

        if !picked.isEmpty {
            lines.append("")
            lines.append("Picked:")
            lines.append(contentsOf: picked.map(Self.line(for:)))
        }

        return lines.joined(separator: "\n")
    }

    private static func line(for item: ShoppingListItem) -> String {
        var text = "• "
        if item.quantity > 1 {
            text += "\(item.quantity) × "
        }
        text += item.name
        if let price = item.price {
            text += " — \(PriceFormatter.danishKrone(price))"
        }
        return text
    }
}

@MainActor
final class ShoppingListStore: ObservableObject {

    @Published private(set) var lists: [ShoppingList] = []
    @Published private(set) var selectedListID: UUID?

    /// The list the main screen is showing.
    var selectedList: ShoppingList? {
        guard let index = selectedIndex else { return nil }
        return lists[index]
    }

    /// The items of the selected list.
    var items: [ShoppingListItem] {
        guard let index = selectedIndex else { return [] }
        return lists[index].items
    }

    private var selectedIndex: Int? {
        guard !lists.isEmpty else { return nil }
        guard let selectedListID,
              let index = lists.firstIndex(where: { $0.id == selectedListID }) else { return 0 }
        return index
    }

    init() {
        load()
    }

    // MARK: - Items

    func add(_ item: ShoppingListItem) {
        guard let index = selectedIndex else { return }
        lists[index].items.insert(item, at: 0)
        save()
    }

    func toggle(_ item: ShoppingListItem) {
        guard let index = selectedIndex,
              let itemIndex = lists[index].items.firstIndex(where: { $0.id == item.id }) else { return }
        lists[index].items[itemIndex].isChecked.toggle()
        save()
    }

    func setQuantity(_ quantity: Int, for item: ShoppingListItem) {
        guard let index = selectedIndex,
              let itemIndex = lists[index].items.firstIndex(where: { $0.id == item.id }) else { return }
        let clamped = min(max(quantity, ShoppingListItem.quantityRange.lowerBound),
                          ShoppingListItem.quantityRange.upperBound)
        guard lists[index].items[itemIndex].quantity != clamped else { return }
        lists[index].items[itemIndex].quantity = clamped
        save()
    }

    func remove(at offsets: IndexSet, in section: [ShoppingListItem]) {
        guard let index = selectedIndex else { return }
        let ids = Set(offsets.map { section[$0].id })
        lists[index].items.removeAll { ids.contains($0.id) }
        save()
    }

    func clearChecked() {
        guard let index = selectedIndex else { return }
        lists[index].items.removeAll { $0.isChecked }
        save()
    }

    // MARK: - Lists

    func select(_ list: ShoppingList) {
        guard lists.contains(where: { $0.id == list.id }) else { return }
        selectedListID = list.id
        save()
    }

    @discardableResult
    func createList(named name: String) -> ShoppingList? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let list = ShoppingList(name: trimmed)
        lists.append(list)
        selectedListID = list.id
        save()
        return list
    }

    func rename(_ list: ShoppingList, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = lists.firstIndex(where: { $0.id == list.id }) else { return }
        lists[index].name = trimmed
        save()
    }

    func delete(_ list: ShoppingList) {
        guard lists.count > 1,
              let index = lists.firstIndex(where: { $0.id == list.id }) else { return }
        lists.remove(at: index)
        if selectedListID == list.id {
            selectedListID = lists.first?.id
        }
        save()
    }

    // MARK: - Persistence

    private struct PersistedState: Codable {
        var lists: [ShoppingList]
        var selectedListID: UUID?
    }

    private static var fileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("shopping-lists.json")
    }

    /// The file the single-list version of the app used.
    private static var legacyFileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("shopping-list.json")
    }

    private func load() {
        if let data = try? Data(contentsOf: Self.fileURL),
           let state = try? JSONDecoder().decode(PersistedState.self, from: data),
           !state.lists.isEmpty {
            lists = state.lists
            if let id = state.selectedListID, lists.contains(where: { $0.id == id }) {
                selectedListID = id
            } else {
                selectedListID = lists.first?.id
            }
            return
        }

        // Move a list saved by the single-list version into its first list.
        if let data = try? Data(contentsOf: Self.legacyFileURL),
           let items = try? JSONDecoder().decode([ShoppingListItem].self, from: data) {
            let list = ShoppingList(name: Self.defaultListName, items: items)
            lists = [list]
            selectedListID = list.id
            try? FileManager.default.removeItem(at: Self.legacyFileURL)
            save()
            return
        }

        let list = ShoppingList(name: Self.defaultListName)
        lists = [list]
        selectedListID = list.id
    }

    private func save() {
        let state = PersistedState(lists: lists, selectedListID: selectedListID)
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }

    private static let defaultListName = "My list"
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
