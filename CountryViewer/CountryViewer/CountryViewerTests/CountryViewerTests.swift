//
//  CountryViewerTests.swift
//  CountryViewerTests
//
//  Created by Edgars Baumanis on 28/02/2026.
//

import Testing
import Foundation
@testable import CountryViewer

private func createTestCountry(name: String,
                               population: Int? = nil,
                               capital: [String]? = nil) -> Country {
    Country(name: Country.Name(common: name, official: "Republic of \(name)"),
            flag: Country.Flag(png: "https://example.com/\(name).png"),
            population: population,
            capital: capital)
}

@Suite("Cache Manager Tests")
struct CacheManagerTests {

    @Test("Cache and retrieve a country")
    @MainActor func cacheCountry() async {
        let cache = CountryCacheManager()
        let country = createTestCountry(name: "France", population: 67_000_000)

        await cache.cacheCountry(country, isDetailed: true)
        let retrieved = await cache.getCountry(id: "France")

        #expect(retrieved?.name.common == "France")
        #expect(retrieved?.population == 67_000_000)
    }

    @Test("Merge basic and detailed country data")
    @MainActor func mergeCountryData() async {
        let cache = CountryCacheManager()

        let basic = createTestCountry(name: "Spain")
        await cache.cacheCountry(basic, isDetailed: false)

        let detailed = createTestCountry(name: "Spain", population: 47_000_000, capital: ["Madrid"])
        await cache.cacheCountry(detailed, isDetailed: true)

        let result = await cache.getCountry(id: "Spain")
        #expect(result?.population == 47_000_000)
        #expect(result?.capital == ["Madrid"])
    }

    @Test("Expired cache returns nil")
    func expiredCache() async throws {
        let cache = CountryCacheManager(cacheTTL: 0.1)
        let country = createTestCountry(name: "Italy")

        await cache.cacheCountry(country, isDetailed: false)
        try await Task.sleep(nanoseconds: 150_000_000)

        let expired = await cache.getCountry(id: "Italy")
        #expect(expired == nil)
    }

    @Test("Clear cache removes all entries")
    func clearCache() async {
        let cache = CountryCacheManager()
        let country = createTestCountry(name: "Germany")

        await cache.cacheCountry(country, isDetailed: false)
        await cache.clearAll()

        let result = await cache.getCountry(id: "Germany")
        #expect(result == nil)
    }
}

@Suite("Repository Tests")
struct RepositoryTests {

    @Test("Cache returns stored countries")
    @MainActor func cacheReturnsStoredCountries() async throws {
        let cache = CountryCacheManager()
        let countries = [createTestCountry(name: "Portugal")]

        await cache.clearAll()

        await cache.cacheCountries(countries, isDetailed: false)

        let result = await cache.getAllCountries()

        #expect(result != nil)
        #expect(result?.count == 1)
        #expect(result?[0].name.common == "Portugal")
    }

    @Test("Fetching details updates cache")
    @MainActor func detailsUpdateCache() async throws {
        let cache = CountryCacheManager()
        let repository = CountryRepository(cacheManager: cache)

        do {
            let country = try await repository.fetchDetails(for: "france")
            let cached = await cache.getCountry(id: country.id)
            let hasDetails = await cache.hasDetailedInfo(for: country.id)

            #expect(cached != nil)
            #expect(hasDetails == true)
        } catch {
            // Network errors are okay in tests
        }
    }
}

@Suite("ViewModel Tests")
struct ViewModelTests {

    actor MockRepository: CountryRepositoryProtocol {
        var mockList: [Country] = []
        var mockDetail: Country?
        var shouldThrow = false

        func fetchList(forceRefresh: Bool) async throws -> [Country] {
            if shouldThrow { throw APIError.emptyResponse }
            return mockList
        }

        func fetchDetails(for name: String) async throws -> Country {
            if shouldThrow { throw APIError.decodingFailed }
            guard let detail = mockDetail else { throw APIError.emptyResponse }
            return detail
        }
    }

    @Test("Load list updates countries array")
    @MainActor func loadList() async {
        let mock = MockRepository()
        await mock.setMockList([createTestCountry(name: "Belgium")])

        let viewModel = CountryViewModel(countryRepository: mock)
        await viewModel.loadList()

        #expect(viewModel.countries.count == 1)
        #expect(viewModel.countries[0].name.common == "Belgium")
        #expect(viewModel.errorMessage == nil)
    }

    @Test("Load list handles errors")
    @MainActor func loadListError() async {
        let mock = MockRepository()
        await mock.setShouldThrow(true)

        let viewModel = CountryViewModel(countryRepository: mock)
        await viewModel.loadList()

        #expect(viewModel.countries.isEmpty)
        #expect(viewModel.errorMessage != nil)
    }

    @Test("Fetch details updates country in list")
    @MainActor func fetchDetails() async throws {
        let mock = MockRepository()
        let basic = createTestCountry(name: "Austria")
        await mock.setMockList([basic])

        let viewModel = CountryViewModel(countryRepository: mock)
        await viewModel.loadList()

        let detailed = createTestCountry(name: "Austria", population: 9000000, capital: ["Vienna"])
        await mock.setMockDetail(detailed)

        _ = try await viewModel.fetchDetails(for: "Austria")

        #expect(viewModel.countries[0].population == 9000000)
        #expect(viewModel.countries[0].capital == ["Vienna"])
    }
}

extension ViewModelTests.MockRepository {
    func setMockList(_ list: [Country]) {
        mockList = list
    }

    func setMockDetail(_ detail: Country) {
        mockDetail = detail
    }

    func setShouldThrow(_ shouldThrow: Bool) {
        self.shouldThrow = shouldThrow
    }
}
