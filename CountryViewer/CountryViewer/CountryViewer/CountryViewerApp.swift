//
//  CountryViewerApp.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 28/02/2026.
//

import SwiftUI

@main
struct CountryViewerApp: App {
    @State var countryViewModel: CountryViewModel
    init() {
        let countryRepository = CountryRepository()
        countryViewModel = .init(countryRepository: countryRepository)
    }
    var body: some Scene {
        WindowGroup {
            CountryListView()
                .environment(countryViewModel)
        }
    }
}
