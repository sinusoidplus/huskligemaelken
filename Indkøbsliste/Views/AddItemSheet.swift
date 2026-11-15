//
//  AddItemSheet.swift
//  Indkøbsliste
//

import SwiftUI

struct AddItemSheet: View {

    var onAdd: (ShoppingListItem) -> Void

    @ObservedObject var favourites: FavouritesStore

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [SallingProduct] = []
    @State private var status: SearchStatus = .idle
    @State private var addedProductIDs = Set<String>()
    @FocusState private var fieldIsFocused: Bool

    enum SearchStatus: Equatable {
        case idle
        case loading
        case loaded
        case failure(String)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Product name or barcode", text: $query)
                            .focused($fieldIsFocused)
                            .submitLabel(.search)
                            .autocorrectionDisabled()
                            .onSubmit { Task { await search() } }
                        if !query.isEmpty {
                            Button {
                                query = ""
                                results = []
                                status = .idle
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !favourites.items.isEmpty {
                    Section {
                        ForEach(favourites.items) { favourite in
                            favouriteRow(favourite)
                        }
                    } header: {
                        Text("Favourites")
                    }
                }

                Section {
                    switch status {
                    case .idle:
                        Text("Search for a product, or type a barcode number to look it up.")
                            .foregroundStyle(.secondary)
                    case .loading:
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Searching…").foregroundStyle(.secondary)
                        }
                    case .loaded:
                        productRows
                    case .failure(let message):
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("Results")
                }
            }
            .navigationTitle("Add item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var productRows: some View {
        if results.isEmpty {
            Button {
                addCustomItem()
            } label: {
                Label("Add “\(query)” as a custom item", systemImage: "plus.circle")
            }
        } else {
            ForEach(results) { product in
                productRow(product)
            }
            Button {
                addCustomItem()
            } label: {
                Label("Add “\(query)” as a custom item", systemImage: "plus.circle")
            }
        }
    }

    private func productRow(_ product: SallingProduct) -> some View {
        HStack(spacing: 12) {
            thumbnail(for: product.imageURL)
            VStack(alignment: .leading, spacing: 3) {
                Text(product.displayName)
                    .lineLimit(2)
                if let price = product.price {
                    Text(PriceFormatter.danishKrone(price))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if addedProductIDs.contains(product.id) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.accentColor)
            } else {
                Button("Add") { add(product) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private func favouriteRow(_ favourite: FavouriteProduct) -> some View {
        let isAdded = addedProductIDs.contains(favourite.id)
        return Button {
            addFavourite(favourite)
        } label: {
            HStack(spacing: 12) {
                thumbnail(for: favourite.imageURLString.flatMap { URL(string: $0) })
                VStack(alignment: .leading, spacing: 3) {
                    Text(favourite.name)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if let price = favourite.price {
                        Text(PriceFormatter.danishKrone(price))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isAdded {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                } else {
                    Image(systemName: "plus.circle")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isAdded)
        .accessibilityLabel(
            isAdded
            ? "\(favourite.name), already added"
            : "Add \(favourite.name) to the list"
        )
    }

    private func thumbnail(for imageURL: URL?) -> some View {
        Group {
            if let imageURL {
                AsyncImage(url: imageURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "shippingbox").foregroundStyle(.secondary)
                }
            } else {
                Image(systemName: "shippingbox").foregroundStyle(.secondary)
            }
        }
        .frame(width: 40, height: 40)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func search() async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        status = .loading
        do {
            results = try await ProductService.shared.search(query: term)
            status = .loaded
        } catch {
            status = .failure(error.localizedDescription)
        }
    }

    private func addFavourite(_ favourite: FavouriteProduct) {
        onAdd(favourite.listItem)
        addedProductIDs.insert(favourite.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func add(_ product: SallingProduct) {
        onAdd(ShoppingListItem(
            name: product.displayName,
            price: product.price,
            imageURLString: product.imageURL?.absoluteString
        ))
        addedProductIDs.insert(product.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func addCustomItem() {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        onAdd(ShoppingListItem(name: name))
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        query = ""
        results = []
        status = .idle
    }
}