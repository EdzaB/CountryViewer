//
//  CountryListRequest.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 02/03/2026.
//

import Foundation

struct CountryListRequest: APIRequest {
    typealias Response = [Country]

    var path: String { "all" }

    var queryItems: [URLQueryItem] {
        let fields = Country.CodingKeys.allCases
            .filter { [.name, .flag].contains($0) }
            .compactMap { $0.rawValue }
            .joined(separator: ",")
        return [URLQueryItem(name: "fields", value: fields)]
    }
}
