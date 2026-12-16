import Foundation

struct Profile {
    let username: String
    let name: String
    let loginName: String
    let bio: String
}

struct ProfileResult: Decodable {
    let username: String
    let firstName: String?
    let lastName: String?
    let bio: String?

    enum CodingKeys: String, CodingKey {
        case username, bio
        case firstName = "first_name"
        case lastName = "last_name"
    }
}

extension Profile {
    init(result: ProfileResult) throws {
        let username = result.username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !username.isEmpty else { throw ProfileServiceError.invalidUsername }
        let fullName = [result.firstName, result.lastName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        self.init(
            username: username,
            name: fullName.isEmpty ? username : fullName,
            loginName: "@\(username)",
            bio: result.bio ?? ""
        )
    }
}

enum ProfileServiceError: Error, Equatable {
    case invalidURL
    case invalidUsername
    case missingToken
    case invalidResponse
    case httpStatus(Int)
    case missingAvatar
}

enum ProfileEndpoint {
    case currentUser
    case user(String)

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration)
    }()

    func request(token: String) throws -> URLRequest {
        guard !token.isEmpty, token.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            throw ProfileServiceError.missingToken
        }
        guard let baseURL = URL(string: Constants.defaultBaseURLString) else {
            throw ProfileServiceError.invalidURL
        }
        let url: URL
        switch self {
        case .currentUser:
            url = baseURL.appending(component: "me")
        case .user(let username):
            guard !username.isEmpty, username != ".", username != "..", !username.contains("/") else {
                throw ProfileServiceError.invalidUsername
            }
            url = baseURL.appending(component: "users").appending(component: username)
        }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    func fetch<T: Decodable>(token: String) async throws -> T {
        let request = try request(token: token)
        let (data, response) = try await Self.session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw ProfileServiceError.invalidResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw ProfileServiceError.httpStatus(response.statusCode)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            print("[ProfileEndpoint.decode] \(T.self), \(data.count) bytes, \(OAuth2Diagnostics.decodingError(error))")
            throw error
        }
    }
}

@MainActor
final class ProfileService {
    static let shared = ProfileService()

    private(set) var profile: Profile?
    private var task: Task<Void, Never>?

    private init() {}

    func fetchProfile(_ token: String, completion: @escaping (Result<Profile, Error>) -> Void) {
        reset()
        task = Task {
            do {
                let result: ProfileResult = try await ProfileEndpoint.currentUser.fetch(token: token)
                let profile = try Profile(result: result)
                guard !Task.isCancelled else { return }
                self.profile = profile
                task = nil
                completion(.success(profile))
            } catch {
                guard !Task.isCancelled else { return }
                task = nil
                print("[ProfileService.fetchProfile] \(String(describing: type(of: error)))")
                completion(.failure(error))
            }
        }
    }

    func reset() {
        task?.cancel()
        task = nil
        profile = nil
    }
}
