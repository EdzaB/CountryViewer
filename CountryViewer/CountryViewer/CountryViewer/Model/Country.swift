//
//  Country.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 28/02/2026.
//

import Foundation

struct Country: Codable, Identifiable, Hashable, Sendable {

    enum CodingKeys: String, CodingKey, CaseIterable {
        case name
        case flag

        // Detail fields
        case population
        case capital
    }

    struct Name: Codable, Hashable, Sendable {
        let common: String
        let official: String?
    }

    struct Flag: Codable, Hashable, Sendable {
        let png: String
    }

    let name: Name
    let flag: Flag

    var population: Int?
    var capital: [String]?

    var hasDetails: Bool {
        population != nil || capital != nil
    }

    nonisolated var id: String { name.common } //Country names by definition are unique

    nonisolated init(name: Name, flag: Flag, population: Int? = nil, capital: [String]? = nil) {
        self.name = name
        self.flag = flag
        self.population = population
        self.capital = capital
    }
}
