//
//  ContentView.swift
//  Indkøbsliste
//

import SwiftUI
import UIKit

struct ContentView: View {

    @StateObject private var store = ShoppingListStore()
    @StateObject private var favourites = FavouritesStore()
    @State private var showScanner = false
    @State private var showAddSheet = false
    @State private var showSettings = false
    @State private var showLists = false

    private var toBuy: [ShoppingListItem] { store.items.filter { !$0.isChecked } }
    private var picked: [ShoppingListItem] { store.items.filter { $0.isChecked } }
    private var hasSomethingToShare: Bool { !store.items.isEmpty }

    var body: some View {
        NavigationStack {
            Group {
                if store.items.isEmpty {
                    emptyState
                } else {
                    listContent
                }
            }
            .navigationTitle(store.selectedList?.name ?? "Shopping list")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: store.selectedList?.shareText ?? "") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share list")
                    .disabled(!hasSomethingToShare)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showLists = true
                    } label: {
                        Image(systemName: "list.bullet")
                    }
                    .accessibilityLabel("Shopping lists")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showScanner = true
                        } label: {
                            Label("Scan a barcode", systemImage: "barcode.viewfinder")
                        }
                        Button {
                            showAddSheet = true
                        } label: {
                            Label("Type a product", systemImage: "text.cursor")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showScanner) {
                ScannerSheet(onAdd: addItem)
            }
            .sheet(isPresented: $showAddSheet) {
                AddItemSheet(onAdd: addItem, favourites: favourites)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showLists) {
                ListsView(store: store)
            }
        }
    }

    private func addItem(_ item: ShoppingListItem) {
        store.add(item)
        favourites.record(item)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Your list is empty", systemImage: "basket.fill")
        } description: {
            Text("Scan a barcode in the supermarket, or search for a product, to add it to your list.")
        } actions: {
            HStack {
                Button {
                    showScanner = true
                } label: {
                    Label("Scan a barcode", systemImage: "barcode.viewfinder")
                }
                .buttonStyle(.borderedProminent)

                Button {
                    showAddSheet = true
                } label: {
                    Label("Type a product", systemImage: "text.cursor")
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var listContent: some View {
        List {
            Section {
                ForEach(toBuy) { item in
                    ShoppingListRow(
                        item: item,
                        onToggle: { store.toggle(item) },
                        onSetQuantity: { store.setQuantity($0, for: item) }
                    )
                }
                .onDelete { store.remove(at: $0, in: toBuy) }
            } header: {
                Text("To buy")
            }

            if !picked.isEmpty {
                Section {
                    ForEach(picked) { item in
                        ShoppingListRow(
                            item: item,
                            onToggle: { store.toggle(item) },
                            onSetQuantity: { store.setQuantity($0, for: item) }
                        )
                    }
                    .onDelete { store.remove(at: $0, in: picked) }

                    Button(role: .destructive) {
                        withAnimation { store.clearChecked() }
                    } label: {
                        Label("Clear picked items", systemImage: "trash")
                    }
                } header: {
                    Text("Picked")
                }
            }
        }
    }
}

struct ShoppingListRow: View {

    let item: ShoppingListItem
    let onToggle: () -> Void
    let onSetQuantity: (Int) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                HStack(spacing: 12) {
                    Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(item.isChecked ? Color.accentColor : Color.secondary)

                    if let urlString = item.imageURLString, let url = URL(string: urlString) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Image(systemName: "shippingbox").foregroundStyle(.secondary)
                        }
                        .frame(width: 40, height: 40)
                        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(item.name)
                                .font(.body)
                                .strikethrough(item.isChecked)
                                .foregroundStyle(item.isChecked ? Color.secondary : Color.primary)
                                .multilineTextAlignment(.leading)
                            if item.quantity > 1 {
                                Text("×\(item.quantity)")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(item.isChecked ? Color.secondary : Color.accentColor)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(
                                        (item.isChecked ? Color.secondary : Color.accentColor).opacity(0.12),
                                        in: Capsule()
                                    )
                            }
                        }
                        if let price = item.price {
                            Text(PriceFormatter.danishKrone(price))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            QuantityStepper(quantity: item.quantity, onChange: onSetQuantity)
        }
    }
}

struct QuantityStepper: View {

    let quantity: Int
    let onChange: (Int) -> Void

    private var range: ClosedRange<Int> { ShoppingListItem.quantityRange }

    var body: some View {
        HStack(spacing: 0) {
            stepButton(
                systemImage: "minus",
                label: "Decrease quantity",
                isEnabled: quantity > range.lowerBound
            ) {
                onChange(quantity - 1)
            }

            Text("\(quantity)")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .frame(minWidth: 22)
                .foregroundStyle(.primary)

            stepButton(
                systemImage: "plus",
                label: "Increase quantity",
                isEnabled: quantity < range.upperBound
            ) {
                onChange(quantity + 1)
            }
        }
        .padding(4)
        .background(Color.secondary.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quantity \(quantity)")
    }

    private func stepButton(
        systemImage: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary.opacity(0.4))
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

#Preview {
    ContentView()
}