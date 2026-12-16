import Foundation
import WebKit

@MainActor
final class ProfileLogoutService {
    static let shared = ProfileLogoutService()

    private init() {}

    func logout(completion: @escaping (Result<Void, Error>) -> Void) {
        do {
            try OAuth2TokenStorage.shared.clear()
        } catch {
            completion(.failure(error))
            return
        }
        OAuth2Service.shared.cancel()
        ProfileService.shared.reset()
        ProfileImageService.shared.reset()
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.fetchDataRecords(ofTypes: types) { records in
            let unsplashRecords = records.filter {
                let host = $0.displayName.lowercased()
                return host == "unsplash.com" || host.hasSuffix(".unsplash.com")
            }
            store.removeData(ofTypes: types, for: unsplashRecords) {
                completion(.success(()))
            }
        }
    }
}
