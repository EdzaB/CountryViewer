//
//  URLError+Refresh.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 02/03/2026.
//

import Foundation

extension URLError {
    func shouldRetry() -> Bool {
        switch code {
        case .timedOut,
             .networkConnectionLost,
             .notConnectedToInternet,
             .cannotFindHost,
             .cannotConnectToHost,
             .dnsLookupFailed:
            return true
        default:
            return false
        }
    }
}
