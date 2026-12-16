import Foundation

struct UserResult: Decodable {
    let profileImage: ProfileImage?

    enum CodingKeys: String, CodingKey {
        case profileImage = "profile_image"
    }
}

struct ProfileImage: Decodable {
    let small: String?
    let medium: String?
    let large: String?

    var avatarURL: URL? {
        for value in [large, medium, small].compactMap({ $0 }) {
            if let url = URL(string: value), url.scheme == "https", url.host != nil {
                return url
            }
        }
        return nil
    }
}

@MainActor
final class ProfileImageService {
    static let shared = ProfileImageService()
    static let didChangeNotification = Notification.Name("ProfileImageServiceDidChange")

    private(set) var avatarURL: URL?
    private var task: Task<Void, Never>?

    private init() {}

    func fetchProfileImageURL(username: String, completion: @escaping (Result<URL, Error>) -> Void) {
        reset()
        task = Task {
            do {
                guard let token = OAuth2TokenStorage.shared.token else {
                    throw ProfileServiceError.missingToken
                }
                let result: UserResult = try await ProfileEndpoint.user(username).fetch(token: token)
                guard let url = result.profileImage?.avatarURL else {
                    throw ProfileServiceError.missingAvatar
                }
                guard !Task.isCancelled else { return }
                avatarURL = url
                task = nil
                NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
                completion(.success(url))
            } catch {
                guard !Task.isCancelled else { return }
                task = nil
                print("[ProfileImageService.fetchProfileImageURL] \(String(describing: type(of: error)))")
                completion(.failure(error))
            }
        }
    }

    func reset() {
        task?.cancel()
        task = nil
        avatarURL = nil
    }
}
