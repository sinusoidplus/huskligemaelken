//
//  ScannerSheet.swift
//  Indkøbsliste
//

import AVFoundation
import SwiftUI

struct ScannerSheet: View {

    var onAdd: (ShoppingListItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var lastCode: String?
    @State private var lastLookupAt = Date.distantPast
    @State private var status: ScanStatus = .idle
    @State private var torchIsOn = false
    @State private var addedProductIDs = Set<String>()

    enum ScanStatus: Equatable {
        case idle
        case searching
        case found(SallingProduct)
        case failure(String)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                BarcodeScannerView(onCodeFound: handleCode)
                    .ignoresSafeArea()
                reticle
            }
            .safeAreaInset(edge: .bottom) { statusCard }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        toggleTorch()
                    } label: {
                        Image(systemName: torchIsOn ? "flashlight.on.fill" : "flashlight.off.fill")
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    private var reticle: some View {
        RoundedRectangle(cornerRadius: 24)
            .stroke(Color.white.opacity(0.9), lineWidth: 3)
            .frame(width: 260, height: 260)
            .overlay(alignment: .top) {
                Text("Align the barcode inside the frame")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.55), in: Capsule())
                    .offset(y: -44)
            }
    }

    @ViewBuilder
    private var statusCard: some View {
        VStack(spacing: 12) {
            switch status {
            case .idle:
                Text("Point the camera at a product barcode")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            case .searching:
                HStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text("Looking up product…")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
            case .found(let product):
                foundCard(product)
            case .failure(let message):
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.yellow)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func foundCard(_ product: SallingProduct) -> some View {
        HStack(spacing: 12) {
            thumbnail(for: product)
            VStack(alignment: .leading, spacing: 3) {
                Text(product.displayName)
                    .font(.headline)
                    .lineLimit(2)
                if let price = product.price {
                    Text(PriceFormatter.danishKrone(price))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if addedProductIDs.contains(product.id) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
            } else {
                Button("Add") { add(product) }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private func thumbnail(for product: SallingProduct) -> some View {
        Group {
            if let url = product.imageURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "shippingbox").foregroundStyle(.secondary)
                }
            } else {
                Image(systemName: "shippingbox").foregroundStyle(.secondary)
            }
        }
        .frame(width: 44, height: 44)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func add(_ product: SallingProduct) {
        let item = ShoppingListItem(
            name: product.displayName,
            price: product.price,
            imageURLString: product.imageURL?.absoluteString,
            barcode: lastCode
        )
        onAdd(item)
        addedProductIDs.insert(product.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        status = .idle
        lastCode = nil
    }

    private func handleCode(_ code: String) {
        let now = Date()
        if code == lastCode, now.timeIntervalSince(lastLookupAt) < 3 { return }
        lastCode = code
        lastLookupAt = now
        status = .searching
        Task {
            do {
                let products = try await ProductService.shared.search(query: code)
                if let product = products.first {
                    status = .found(product)
                } else {
                    status = .failure("No product matches the code \(code)")
                }
            } catch {
                status = .failure(error.localizedDescription)
            }
        }
    }

    private func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = torchIsOn ? .off : .on
            device.unlockForConfiguration()
            torchIsOn.toggle()
        } catch {
            // The torch is a nice-to-have; ignore configuration failures.
        }
    }
}