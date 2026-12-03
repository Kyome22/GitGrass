import AllocatedUnfairLock
import Foundation
import Testing

@testable import DataSource
@testable import Model

struct AccountSettingsStoreTests {
    @MainActor @Test
    func viewAppeared() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = AccountSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            keychainClient: testDependency(of: KeychainClient.self) {
                $0.getString = { key in
                    if key == "personalAccessToken" {
                        "dummy-token"
                    } else {
                        nil
                    }
                }
            }
        ))
        await sut.send(.viewAppeared(""))
        #expect(sut.personalAccessToken == "dummy-token")
        #expect(sut.tokenIsAlreadyStored)
    }

    @MainActor @Test
    func usernameSubmitted() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let username = AllocatedUnfairLock(initialState: "dummy1")
        let sut = AccountSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            keychainClient: testDependency(of: KeychainClient.self) {
                $0.getString = { key in
                    if key == "personalAccessToken" {
                        "dummy-token"
                    } else {
                        nil
                    }
                }
            },
            urlSessionClient: testDependency(of: URLSessionClient.self) {
                $0.data = { request in
                    let data = try! JSONEncoder().encode(GraphQLResult(
                        user: .init(
                            contributionsCollection: .init(
                                contributionCalendar: .init(
                                    totalContributions: 0,
                                    weeks: []
                                )
                            )
                        )
                    ))
                    let response = HTTPURLResponse(
                        url: request.url!,
                        statusCode: 200,
                        httpVersion: nil,
                        headerFields: nil
                    )!
                    return (data, response)
                }
            },
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.string = { key in
                    if key == "username" {
                        username.withLock(\.self)
                    } else {
                        nil
                    }
                }
                $0.setString = { value, key in
                    if key == "username" {
                        username.withLock { $0 = value }
                    }
                }
            }
        ))
        sut.username = "dummy2"
        await sut.send(.usernameSubmitted)
        #expect(username.withLock(\.self) == "dummy2")
        #expect(appState.withLock(\.imageProperties.latestValue) == .init(
            dayData: [],
            color: .monochrome,
            style: .block,
            period: .lastYear
        ))
    }

    @MainActor @Test
    func updateButtonTapped() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = AccountSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            keychainClient: testDependency(of: KeychainClient.self) {
                $0.getString = { key in
                    if key == "personalAccessToken" {
                        "dummy-token"
                    } else {
                        nil
                    }
                }
            },
            urlSessionClient: testDependency(of: URLSessionClient.self) {
                $0.data = { request in
                    let data = try! JSONEncoder().encode(GraphQLResult(
                        user: .init(
                            contributionsCollection: .init(
                                contributionCalendar: .init(
                                    totalContributions: 0,
                                    weeks: []
                                )
                            )
                        )
                    ))
                    let response = HTTPURLResponse(
                        url: request.url!,
                        statusCode: 200,
                        httpVersion: nil,
                        headerFields: nil
                    )!
                    return (data, response)
                }
            },
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.string = { key in
                    key == "username" ? "dummy" : nil
                }
            }
        ))
        await sut.send(.updateButtonTapped)
        #expect(appState.withLock(\.imageProperties.latestValue) == .init(
            dayData: [],
            color: .monochrome,
            style: .block,
            period: .lastYear
        ))
    }

    @MainActor @Test
    func resetButtonTapped() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let personalAccessToken = AllocatedUnfairLock<String?>(initialState: "dummy-token")
        let sut = AccountSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            keychainClient: testDependency(of: KeychainClient.self) {
                $0.getString = { key in
                    if key == "personalAccessToken" {
                        personalAccessToken.withLock(\.self)
                    } else {
                        nil
                    }
                }
                $0.remove = { key in
                    if key == "personalAccessToken" {
                        personalAccessToken.withLock { $0 = nil }
                    }
                }
            }
        ))
        await sut.send(.resetButtonTapped)
        #expect(sut.personalAccessToken == "")
        #expect(sut.tokenIsAlreadyStored == false)
    }

    @MainActor @Test
    func saveButtonTapped() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let personalAccessToken = AllocatedUnfairLock<String?>(initialState: nil)
        let sut = AccountSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            keychainClient: testDependency(of: KeychainClient.self) {
                $0.getString = { key in
                    if key == "personalAccessToken" {
                        personalAccessToken.withLock(\.self)
                    } else {
                        nil
                    }
                }
                $0.set = { value, key in
                    if key == "personalAccessToken" {
                        personalAccessToken.withLock { $0 = value }
                    }
                }
            }
        ))
        sut.personalAccessToken = "dummy-token"
        await sut.send(.saveButtonTapped)
        #expect(sut.personalAccessToken == "dummy-token")
        #expect(sut.tokenIsAlreadyStored)
    }
}
