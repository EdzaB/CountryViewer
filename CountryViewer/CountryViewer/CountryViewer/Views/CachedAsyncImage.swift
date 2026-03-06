//
//  CachedAsyncImage.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 06/03/2026.
//

import SwiftUI

struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: URL?
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?

    // Shared session with a disk-backed cache so flag images survive app restarts
    private static var session: URLSession {
        let cache = URLCache(
            memoryCapacity: 20 * 1024 * 1024,  // 20 MB
            diskCapacity: 50 * 1024 * 1024      // 50 MB
        )
        let config = URLSessionConfiguration.default
        config.urlCache = cache
        config.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: config)
    }

    var body: some View {
        Group {
            if let loadedImage {
                content(Image(uiImage: loadedImage))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url, loadedImage == nil else { return }
            await loadImage(from: url)
        }
    }

    private func loadImage(from url: URL) async {
        do {
            let (data, _) = try await Self.session.data(from: url)
            if let uiImage = UIImage(data: data) {
                loadedImage = uiImage
            }
        } catch {
            #if DEBUG
            print("Failed to load image: \(error.localizedDescription)")
            #endif
        }
    }
}
