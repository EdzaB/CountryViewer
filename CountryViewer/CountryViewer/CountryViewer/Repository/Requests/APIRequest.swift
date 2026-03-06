//
//  APIRequest.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 02/03/2026.
//

import Foundation

protocol APIRequest {
    associatedtype Response: Decodable

    var path: String { get }
    var queryItems: [URLQueryItem] { get }
}
