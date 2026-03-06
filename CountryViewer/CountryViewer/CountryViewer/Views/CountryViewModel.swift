//
//  CountryViewModel.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 03/03/2026.
//

import Foundation

@Observable class CountryViewModel {
    var countries: [Country] = []
    var searchText: String = ""
    var isLoading = false
    var errorMessage: String?

    var filteredCountries: [Country] {
        guard !searchText.isEmpty else { return countries }
        return countries.filter { $0.name.common.starts(with: searchText.uppercased() ) }
    }

    private let countryRepository: CountryRepositoryProtocol

    init(countryRepository: CountryRepositoryProtocol) {
        self.countryRepository = countryRepository
    }

    func loadList(forceRefresh: Bool = false) async {
        isLoading = true
        errorMessage = nil

        do {
            let list = try await countryRepository.fetchList(forceRefresh: forceRefresh)
            countries = list.sorted(by: { $0.name.common < $1.name.common })
        } catch {
            errorMessage = "Failed to load countries: \(error.localizedDescription)"
            countries = []
        }

        isLoading = false
    }

    func fetchDetails(for countryId: String) async throws -> Country {
        let detailedCountry = try await countryRepository.fetchDetails(for: countryId)

        if let index = countries.firstIndex(where: { $0.id == countryId }) {
            countries[index] = detailedCountry
        } else {
            // If for some reason the country isn't in the list, add it
            countries.append(detailedCountry)
            countries.sort { $0.name.common < $1.name.common }
        }

        return detailedCountry
    }
}
