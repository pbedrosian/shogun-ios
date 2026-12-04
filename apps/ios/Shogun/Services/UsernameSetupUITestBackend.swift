#if DEBUG
    import Foundation
    import os

    final class UsernameSetupUITestBackend: URLProtocol, @unchecked Sendable {
        private static let loadCount = OSAllocatedUnfairLock(initialState: 0)
        private static let claimCount = OSAllocatedUnfairLock(initialState: 0)

        @MainActor static func service() -> UsernameSetupService? {
            guard ProcessInfo.processInfo.arguments.contains("-username-setup-ui"),
                let config = try? AuthConfiguration(
                    info: [
                        "SUPABASE_URL": "https://username-fixture.invalid",
                        "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_ui_fixture",
                    ], allowLocalHTTP: false)
            else { return nil }
            let sessionConfig = URLSessionConfiguration.ephemeral
            sessionConfig.protocolClasses = [Self.self]
            let http = BackendHTTPClient(config: config, session: URLSession(configuration: sessionConfig))
            return UsernameSetupService(
                backend: AuthenticatedBackendClient(http: http, token: { "fixture-token" }))
        }

        override class func canInit(with request: URLRequest) -> Bool {
            request.url?.host == "username-fixture.invalid"
        }

        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            guard let url = request.url else { return }
            let payload: String
            let status: Int
            switch url.path {
            case "/rest/v1/rpc/get_profile_username":
                let isFirstLoad = Self.loadCount.withLock { count in
                    count += 1
                    return count == 1
                }
                status = isFirstLoad ? 404 : 200
                payload = isFirstLoad ? "{}" : #"{"username":null}"#
            case "/rest/v1/rpc/claim_profile_username":
                status = 200
                let attempt = Self.claimCount.withLock { count in
                    count += 1
                    return count
                }
                switch attempt {
                case 1: payload = #"{"status":"invalid"}"#
                case 2: payload = #"{"status":"unavailable"}"#
                default: payload = #"{"status":"assigned","username":"fixture_fan"}"#
                }
            default:
                status = 404
                payload = "{}"
            }
            guard let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil,
                headerFields: ["Content-Type": "application/json"])
            else { return }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(payload.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }

        override func stopLoading() {}
    }
#endif
