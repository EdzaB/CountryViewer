//
//  CountryDetailsRequest.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 02/03/2026.
//

import Foundation

struct CountryDetailsRequest: APIRequest {
    typealias Response = [Country]

    let name: String

    var path: String {
        return "name/\(name)"
    }

    var queryItems: [URLQueryItem] {
        let fields = Country.CodingKeys.allCases
            .compactMap { $0.rawValue }
            .joined(separator: ",")
        return [URLQueryItem(name: "fields", value: fields)]
    }
}
