//
//  CountryListView.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 03/03/2026.
//

import SwiftUI

struct CountryListView: View {
    @Environment(CountryViewModel.self) private var viewModel

    var body: some View {
        @Bindable var viewModel = viewModel
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.countries.isEmpty {
                    loadingView
                } else if viewModel.countries.isEmpty {
                    emptyView
                } else {
                    countryList
                }
            }
            .navigationTitle("Countries")
            .searchable(text: $viewModel.searchText, prompt: "Search countries")
            .navigationDestination(for: Country.self) { country in
                CountryDetailsView(country: country)
            }
            .task {
                await viewModel.loadList()
            }
            .refreshable {
                await viewModel.loadList(forceRefresh: true)
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .controlSize(.large)
            Text("Loading Countries...")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("No Countries Available", systemImage: "globe.badge.chevron.backward")
        } description: {
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
            } else {
                Text("Unable to load countries. Pull down to refresh.")
            }
        } actions: {
            Button("Try Again") {
                Task {
                    await viewModel.loadList()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var countryList: some View {
        List(viewModel.filteredCountries) { country in
            NavigationLink(value: country) {
                HStack {
                    CachedAsyncImage(url: URL(string: country.flag.png)) { image in
                        image
                            .resizable()
                            .scaledToFit()
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(width: 50, height: 40)

                    VStack(alignment: .leading) {
                        Text(country.name.common)
                            .font(.headline)
                            .lineLimit(1)

                        if let official = country.name.official {
                            Text(official)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
    }
}
