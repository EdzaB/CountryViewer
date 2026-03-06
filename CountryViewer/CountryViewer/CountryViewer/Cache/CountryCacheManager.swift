//
//  CountryCacheManager.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 05/03/2026.
//

import Foundation

actor CountryCacheManager {

    private struct CacheEntry: Codable {
        let country: Country
        let timestamp: Date
        let isDetailed: Bool

        func isExpired(ttl: TimeInterval) -> Bool {
            Date().timeIntervalSince(timestamp) > ttl
        }
    }

    private struct CacheStore: Codable {
        var entries: [String: CacheEntry]
    }

    private var memoryCache: [String: CacheEntry] = [:]
    private let cacheTTL: TimeInterval
    private let diskCacheURL: URL
    private let maxMemoryCacheSize: Int
    private var diskCacheLoaded = false

    init(cacheTTL: TimeInterval = 3600,
         maxMemoryCacheSize: Int = 250,
         cacheDirectory: FileManager.SearchPathDirectory = .cachesDirectory) {
        self.cacheTTL = cacheTTL
        self.maxMemoryCacheSize = maxMemoryCacheSize

        let cacheDir = FileManager.default.urls(for: cacheDirectory, in: .userDomainMask)[0]
        self.diskCacheURL = cacheDir.appendingPathComponent("countries_cache.json")
    }

    func getCountry(id: String) -> Country? {
        ensureDiskCacheLoaded()

        guard let entry = memoryCache[id], !entry.isExpired(ttl: cacheTTL) else {
            return nil
        }
        return entry.country
    }

    func getAllCountries() -> [Country]? {
        ensureDiskCacheLoaded()

        guard !memoryCache.isEmpty else {
            return nil
        }

        let validEntries = memoryCache.values.filter { !$0.isExpired(ttl: cacheTTL) }

        guard !validEntries.isEmpty else {
            return nil
        }

        return validEntries.map { $0.country }.sorted { $0.name.common < $1.name.common }
    }

    func cacheCountry(_ country: Country, isDetailed: Bool = false) {
        ensureDiskCacheLoaded()

        let mergedCountry: Country
        let finalIsDetailed: Bool

        if let existingEntry = memoryCache[country.id] {
            mergedCountry = mergeCountries(existing: existingEntry.country, new: country, newIsDetailed: isDetailed)
            finalIsDetailed = isDetailed || existingEntry.isDetailed
        } else {
            mergedCountry = country
            finalIsDetailed = isDetailed
        }

        let entry = CacheEntry(
            country: mergedCountry,
            timestamp: Date(),
            isDetailed: finalIsDetailed
        )

        memoryCache[country.id] = entry
        enforceCacheSizeLimit()
        saveDiskCacheAsync()
    }

    func cacheCountries(_ countries: [Country], isDetailed: Bool = false) {
        ensureDiskCacheLoaded()

        for country in countries {
            let mergedCountry: Country
            let finalIsDetailed: Bool

            if let existingEntry = memoryCache[country.id] {
                mergedCountry = mergeCountries(existing: existingEntry.country, new: country, newIsDetailed: isDetailed)
                finalIsDetailed = isDetailed || existingEntry.isDetailed
            } else {
                mergedCountry = country
                finalIsDetailed = isDetailed
            }

            let entry = CacheEntry(
                country: mergedCountry,
                timestamp: Date(),
                isDetailed: finalIsDetailed
            )

            memoryCache[country.id] = entry
        }

        enforceCacheSizeLimit()
        saveDiskCacheAsync()
    }

    func hasDetailedInfo(for id: String) -> Bool {
        ensureDiskCacheLoaded()

        guard let entry = memoryCache[id], !entry.isExpired(ttl: cacheTTL) else {
            return false
        }
        return entry.isDetailed
    }

    func clearAll() {
        memoryCache.removeAll()
        try? FileManager.default.removeItem(at: diskCacheURL)
    }

    // MARK: - Private Methods

    private func ensureDiskCacheLoaded() {
        guard !diskCacheLoaded else { return }
        diskCacheLoaded = true
        loadDiskCache()
    }

    private func mergeCountries(existing: Country, new: Country, newIsDetailed: Bool) -> Country {
        let finalPopulation: Int?
        let finalCapital: [String]?

        if newIsDetailed {
            finalPopulation = new.population
            finalCapital = new.capital
        } else {
            finalPopulation = existing.population ?? new.population
            finalCapital = existing.capital ?? new.capital
        }

        return Country(name: new.name,
                       flag: new.flag,
                       population: finalPopulation,
                       capital: finalCapital)
    }

    private func enforceCacheSizeLimit() {
        guard memoryCache.count > maxMemoryCacheSize else { return }

        let sortedEntries = memoryCache.sorted { $0.value.timestamp < $1.value.timestamp }
        let toRemove = sortedEntries.prefix(memoryCache.count - maxMemoryCacheSize)

        toRemove.forEach { key, _ in
            memoryCache.removeValue(forKey: key)
        }
    }

    private func loadDiskCache() {
        guard FileManager.default.fileExists(atPath: diskCacheURL.path) else {
            return
        }

        do {
            let data = try Data(contentsOf: diskCacheURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            let cacheStore = try decoder.decode(CacheStore.self, from: data)
            memoryCache = cacheStore.entries.filter { !$0.value.isExpired(ttl: cacheTTL) }

        } catch {
            #if DEBUG
            print("Failed to load disk cache: \(error.localizedDescription)")
            #endif
        }
    }

    private func saveDiskCacheAsync() {
        let cacheStore = CacheStore(entries: memoryCache)
        let url = diskCacheURL

        Task.detached {
            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

                let data = try encoder.encode(cacheStore)
                try data.write(to: url, options: [.atomic])

            } catch {
                #if DEBUG
                print("Failed to save disk cache: \(error.localizedDescription)")
                #endif
            }
        }
    }
}
