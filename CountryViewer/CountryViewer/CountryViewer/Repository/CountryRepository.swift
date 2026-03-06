//
//  CountryRepository.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 28/02/2026.
//

import Foundation

protocol CountryRepositoryProtocol {
    func fetchList(forceRefresh: Bool) async throws -> [Country]
    func fetchDetails(for name: String) async throws -> Country
}

enum APIError: Error, LocalizedError {
    case invalidResponse
    case httpStatus(Int)
    case emptyResponse
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Received an invalid response from the server."
        case .httpStatus(let code):
            return "Server returned status code \(code)."
        case .emptyResponse:
            return "No data was returned."
        case .decodingFailed:
            return "Failed to process the server response."
        }
    }
}

struct CountryRepository: CountryRepositoryProtocol {

    private let baseURL: URL = URL(string: "https://restcountries.com/v4/")! //forcing, because its known and tested

    internal let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        let session = URLSession(configuration: configuration)
        return session
    }()

    internal let jsonDecoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private let cacheManager: CountryCacheManager

    init(cacheManager: CountryCacheManager = CountryCacheManager()) {
        self.cacheManager = cacheManager
    }

    private func handleRequest<T: Decodable>(in session: URLSession, for request: URLRequest, retryCount: Int = 2) async throws -> T {

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            guard (200..<300).contains(httpResponse.statusCode) else {
                throw APIError.httpStatus(httpResponse.statusCode)
            }

            guard !data.isEmpty else {
                throw APIError.emptyResponse
            }

            do {
                return try jsonDecoder.decode(T.self, from: data)
            } catch {
                throw APIError.decodingFailed
            }

        } catch let error as URLError where retryCount > 0 && error.shouldRetry() {
            return try await handleRequest(in: session, for: request, retryCount: retryCount - 1)
        } catch {
            throw error
        }
    }

    func perform<R: APIRequest>(_ request: R) async throws -> R.Response {
        var url = baseURL.appending(path: request.path)

        if !request.queryItems.isEmpty {
            url = url.appending(queryItems: request.queryItems)
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "GET"

        return try await handleRequest(in: session, for: urlRequest)
    }

    func fetchList(forceRefresh: Bool = false) async throws -> [Country] {
        if !forceRefresh, let cachedCountries = await cacheManager.getAllCountries() {
            return cachedCountries
        }

        let countries = try await perform(CountryListRequest())
        await cacheManager.cacheCountries(countries, isDetailed: false)

        return countries
    }

    func fetchDetails(for name: String) async throws -> Country {
        let countries = try await perform(CountryDetailsRequest(name: name))
        guard let country = countries.first else {
            throw APIError.decodingFailed
        }

        await cacheManager.cacheCountry(country, isDetailed: true)

        return country
    }
}
