#if DEBUG
    import UIKit

    /// Local transport for the artwork UI test. The app still sends and decodes its normal requests.
    final class ProfileArtworkUITestBackend: URLProtocol, @unchecked Sendable {
        @MainActor static func service(for userID: UUID) -> ProfileArtworkService? {
            guard ProcessInfo.processInfo.arguments.contains("-profile-artwork-ui"),
                let config = try? AuthConfiguration(
                    info: [
                        "SUPABASE_URL": "https://profile-fixture.invalid",
                        "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_ui_fixture",
                    ], allowLocalHTTP: false)
            else { return nil }
            let sessionConfig = URLSessionConfiguration.ephemeral
            sessionConfig.protocolClasses = [Self.self]
            let http = BackendHTTPClient(config: config, session: URLSession(configuration: sessionConfig))
            return ProfileArtworkService(
                backend: AuthenticatedBackendClient(http: http, token: { "fixture-token" }),
                userID: userID)
        }

        override class func canInit(with request: URLRequest) -> Bool {
            request.url?.host == "profile-fixture.invalid"
        }

        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            guard let url = request.url else { return }
            let body: Data
            let status: Int
            switch (request.httpMethod, url.path) {
            case ("GET", "/rest/v1/profiles"):
                let name = ProcessInfo.processInfo.environment["SHOGUN_UI_PROFILE_DISPLAY_NAME"]
                    ?? "Artwork Fixture"
                body = (try? JSONEncoder().encode([["display_name": name]])) ?? Data()
                status = 200
            case ("PATCH", "/rest/v1/profiles"):
                body = Data()
                status = 204
            case ("POST", "/rest/v1/rpc/get_profile_artwork"):
                let size = CGSize(width: 120, height: 80)
                let image = UIGraphicsImageRenderer(size: size).image { context in
                    context.cgContext.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.7, alpha: 1))
                    context.cgContext.fill(CGRect(origin: .zero, size: size))
                }
                let jpeg = image.jpegData(compressionQuality: 0.8)
                body = (try? JSONEncoder().encode(ProfileArtwork(photo: jpeg, banner: jpeg))) ?? Data()
                status = 200
            case ("POST", "/rest/v1/rpc/save_profile_artwork"):
                body = Data("{}".utf8)
                status = 200
            default:
                body = Data()
                status = 404
            }
            guard let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil,
                headerFields: ["Content-Type": "application/json"])
            else { return }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if !body.isEmpty { client?.urlProtocol(self, didLoad: body) }
            client?.urlProtocolDidFinishLoading(self)
        }

        override func stopLoading() {}
    }
#endif
