import AllocatedUnfairLock
import Foundation
import Testing

@testable import DataSource
@testable import Model

struct ContributionServiceTests {
    @Test
    func initializeStreams_sends_userDefaults_values() {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = ContributionService(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.integer = { key in
                    switch key {
                    case "cycle": 15
                    case "color": 1
                    case "style": 1
                    case "period": 2
                    default: 0
                    }
                }
            }
        ))
        sut.initializeStreams()
        #expect(appState.withLock(\.cycles.latestValue) == .minutes15)
        #expect(appState.withLock(\.imageProperties.latestValue) == .init(
            dayData: DayData.emptyYear,
            color: .greenGrass,
            style: .dot,
            period: .pastSevenDays
        ))
    }

    @Test
    func stopPolling() {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        appState.withLock {
            $0.pollingTask = Task {
                try? await Task.sleep(for: .seconds(5))
            }
        }
        let sut = ContributionService(.testDependencies(
            appStateClient: .testDependency(appState)
        ))
        sut.stopPolling()
        #expect(appState.withLock(\.pollingTask) == nil)
    }

    @Test
    func startPolling() {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = ContributionService(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.integer = { key in
                    key == "cycle" ? 5 : 0
                }
            }
        ))
        sut.startPolling()
        #expect(appState.withLock(\.pollingTask)?.isCancelled == false)
        appState.withLock {
            $0.pollingTask?.cancel()
            $0.pollingTask = nil
        }
    }

    @Test
    func updateCycle() {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = ContributionService(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.integer = { key in
                    key == "cycle" ? 15 : 0
                }
            }
        ))
        sut.updateCycle()
        #expect(appState.withLock(\.cycles.latestValue) == .minutes15)
    }

    @Test(arguments: [
        .init(
            input: nil,
            expect: .init(dayData: DayData.emptyYear, color: .greenGrass, style: .dot, period: .pastFiveWeeks)
        ),
        .init(
            input: DayData.mockYear,
            expect: .init(dayData: DayData.mockYear, color: .greenGrass, style: .dot, period: .pastFiveWeeks)
        ),
    ] as [ImageInfoProperty])
    func updateImageInfo(_ property: ImageInfoProperty) {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = ContributionService(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.integer = { key in
                    switch key {
                    case "color": 1
                    case "style": 1
                    case "period": 1
                    default: 0
                    }
                }
            }
        ))
        sut.updateImageInfo(with: property.input)
        #expect(appState.withLock(\.imageProperties.latestValue) == property.expect)
    }

    @Test(arguments: [
        .init(
            username: nil,
            token: nil,
            statusCode: 400,
            expectImageProperties: .default,
            expectError: nil
        ),
        .init(
            username: "dummy",
            token: nil,
            statusCode: 400,
            expectImageProperties: .default,
            expectError: nil
        ),
        .init(
            username: "dummyUser",
            token: "dummyToken",
            statusCode: 400,
            expectImageProperties: .default,
            expectError: .fetchContributionsFailed(ContributionRepository.OperationError.invalidResponse)
        ),
        .init(
            username: "dummyUser",
            token: "dummyToken",
            statusCode: 200,
            expectImageProperties: .init(dayData: [], color: .monochrome, style: .block, period: .pastYear),
            expectError: nil
        ),
    ] as [ContributionsProperty])
    func fetchContributions(_ property: ContributionsProperty) async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = ContributionService(.testDependencies(
            appStateClient: .testDependency(appState),
            keychainClient: testDependency(of: KeychainClient.self) {
                $0.getString = { key in
                    switch key {
                    case "personalAccessToken": property.token
                    default: nil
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
                        statusCode: property.statusCode,
                        httpVersion: nil,
                        headerFields: nil
                    )!
                    return (data, response)
                }
            },
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.integer = { _ in 0 }
                $0.string = { key in
                    switch key {
                    case "username": property.username
                    default: nil
                    }
                }
            }
        ))
        await sut.fetchContributions()
        #expect(appState.withLock(\.imageProperties.latestValue) == property.expectImageProperties)
        #expect(appState.withLock(\.errors.latestValue) == property.expectError)
    }
}

struct ImageInfoProperty {
    var input: [[DayData]]?
    var expect: ImageProperties
}

struct ContributionsProperty {
    var username: String?
    var token: String?
    var statusCode: Int
    var expectImageProperties: ImageProperties
    var expectError: GGError?
}

extension DayData {
    private static let mockDay = DayData(level: 1, count: 1, date: "")
    private static let mockWeek = [DayData](repeating: DayData.mockDay, count: 7)
    static let mockYear = [[DayData]](repeating: DayData.mockWeek, count: 53)
}

extension GraphQLResult {
    static let mockEmpty = GraphQLResult(
        user: .init(
            contributionsCollection: .init(
                contributionCalendar: .init(
                    totalContributions: 0,
                    weeks: []
                )
            )
        )
    )
}
