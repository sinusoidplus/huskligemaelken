//
//  ListsView.swift
//  Indkøbsliste
//

import SwiftUI

/// Lets the user create, rename, switch between and delete shopping lists.
struct ListsView: View {

    @ObservedObject var store: ShoppingListStore

    @Environment(\.dismiss) private var dismiss
    @State private var showCreateAlert = false
    @State private var newListName = ""
    @State private var listBeingRenamed: ShoppingList?
    @State private var renameText = ""
    @State private var showRenameAlert = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.lists) { list in
                        row(for: list)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if store.lists.count > 1 {
                                    Button(role: .destructive) {
                                        withAnimation { store.delete(list) }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                Button {
                                    beginRename(list)
                                } label: {
                                    Label("Rename", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                    }
                } footer: {
                    Text("Favourites are shared across all your lists.")
                }
            }
            .navigationTitle("Lists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        newListName = ""
                        showCreateAlert = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("New list")
                }
            }
            .alert("New list", isPresented: $showCreateAlert) {
                TextField("List name", text: $newListName)
                Button("Cancel", role: .cancel) {
                    newListName = ""
                }
                Button("Create") {
                    withAnimation { store.createList(named: newListName) }
                    newListName = ""
                }
                .disabled(trimmed(newListName).isEmpty)
            } message: {
                Text("Give your list a name, for example Weekly shop.")
            }
            .alert("Rename list", isPresented: $showRenameAlert) {
                TextField("List name", text: $renameText)
                Button("Cancel", role: .cancel) {
                    listBeingRenamed = nil
                }
                Button("Save") {
                    if let listBeingRenamed {
                        store.rename(listBeingRenamed, to: renameText)
                    }
                    listBeingRenamed = nil
                }
                .disabled(trimmed(renameText).isEmpty)
            }
        }
    }

    private func row(for list: ShoppingList) -> some View {
        Button {
            store.select(list)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "basket")
                    .font(.body)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 30, height: 30)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(list.name)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle(for: list))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                if isSelected(list) {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected(list) ? [.isSelected] : [])
    }

    private func subtitle(for list: ShoppingList) -> String {
        let total = list.items.count
        guard total > 0 else { return "Empty" }
        let toBuy = list.items.filter { !$0.isChecked }.count
        return "\(toBuy) to buy · \(total) item\(total == 1 ? "" : "s")"
    }

    private func isSelected(_ list: ShoppingList) -> Bool {
        store.selectedListID == list.id
    }

    private func beginRename(_ list: ShoppingList) {
        listBeingRenamed = list
        renameText = list.name
        showRenameAlert = true
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

#Preview {
    ListsView(store: ShoppingListStore())
}
