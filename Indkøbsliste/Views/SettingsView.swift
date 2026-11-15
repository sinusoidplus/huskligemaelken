//
//  SettingsView.swift
//  Indkøbsliste
//

import SwiftUI

struct SettingsView: View {

    @Environment(\.dismiss) private var dismiss

    private var hasAPIKey: Bool {
        ApiKeyManager.shared.has(key: "SALLING_GROUP_API_KEY")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Salling Group API")
                        Spacer()
                        Image(systemName: hasAPIKey ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(hasAPIKey ? Color.green : Color.orange)
                    }
                    if !hasAPIKey {
                        Text("Create a free API key at developer.sallinggroup.com to search products from Bilka, Føtex and Netto. Enter the key in this app when asked, then rebuild.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Link("developer.sallinggroup.com", destination: URL(string: "https://developer.sallinggroup.com")!)
                } header: {
                    Text("Product lookup")
                }

                Section {
                    LabeledContent("Product data", value: "Bilka, Føtex & Netto")
                } header: {
                    Text("About")
                } footer: {
                    Text("Indkøbsliste keeps your shopping list on this device only.")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}