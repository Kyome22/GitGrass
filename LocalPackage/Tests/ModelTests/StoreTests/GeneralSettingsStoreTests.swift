import AllocatedUnfairLock
import ServiceManagement
import Testing

@testable import DataSource
@testable import Model

struct GeneralSettingsStoreTests {
    @MainActor @Test
    func viewAppeared_reloads_launch_at_login_changed_while_hidden() async {
        let isEnabled = AllocatedUnfairLock(initialState: true)
        let sut = GeneralSettingsStore(.testDependencies(
            smAppServiceClient: testDependency(of: SMAppServiceClient.self) {
                $0.status = { isEnabled.withLock(\.self) ? .enabled : .notRegistered }
            }
        ))
        await sut.send(.viewAppeared("GeneralSettingsStoreTests"))
        #expect(sut.launchAtLoginIsEnabled)
        isEnabled.withLock { $0 = false }
        await sut.send(.viewAppeared("GeneralSettingsStoreTests"))
        #expect(!sut.launchAtLoginIsEnabled)
    }

    @MainActor @Test
    func cyclePickerSelected() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = GeneralSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.setInteger = { value, key in
                    callStack.withLock { $0.append("setInteger: \(key)-\(value)") }
                }
            }
        ))
        await sut.send(.cyclePickerSelected(.minutes10))
        #expect(callStack.withLock(\.self) == ["setInteger: cycle-10"])
        #expect(appState.withLock(\.cycles.latestValue) == .minutes5)
    }

    @MainActor @Test
    func colorPickerSelected() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = GeneralSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.setInteger = { value, key in
                    callStack.withLock { $0.append("setInteger: \(key)-\(value)") }
                }
            }
        ))
        await sut.send(.colorPickerSelected(.greenGrass))
        #expect(callStack.withLock(\.self) == ["setInteger: color-1"])
        #expect(appState.withLock(\.imageProperties.latestValue) == .default)
    }

    @MainActor @Test
    func stylePickerSelected() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = GeneralSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.setInteger = { value, key in
                    callStack.withLock { $0.append("setInteger: \(key)-\(value)") }
                }
            }
        ))
        await sut.send(.stylePickerSelected(.dot))
        #expect(callStack.withLock(\.self) == ["setInteger: style-1"])
        #expect(appState.withLock(\.imageProperties.latestValue) == .default)
    }

    @MainActor @Test
    func periodPickerSelected() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = GeneralSettingsStore(.testDependencies(
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.setInteger = { value, key in
                    callStack.withLock { $0.append("setInteger: \(key)-\(value)") }
                }
            }
        ))
        await sut.send(.periodPickerSelected(.pastFiveWeeks))
        #expect(callStack.withLock(\.self) == ["setInteger: period-1"])
        #expect(appState.withLock(\.imageProperties.latestValue) == .default)
    }

    @MainActor @Test
    func launchAtLoginToggleSwitched_success() async {
        let sut = GeneralSettingsStore(
            .testDependencies(
                smAppServiceClient: testDependency(of: SMAppServiceClient.self) {
                    $0.status = { .enabled }
                    $0.register = { /* No Error Thrown */ }
                }
            ),
            launchAtLoginIsEnabled: false
        )
        await sut.send(.launchAtLoginToggleSwitched(true))
        #expect(sut.launchAtLoginIsEnabled == true)
    }

    @MainActor @Test
    func launchAtLoginToggleSwitched_failure() async {
        let sut = GeneralSettingsStore(
            .testDependencies(
                smAppServiceClient: testDependency(of: SMAppServiceClient.self) {
                    $0.status = { .notRegistered }
                    $0.register = {
                        throw NSError(
                            domain: SMAppServiceErrorDomain,
                            code: kSMErrorAuthorizationFailure
                        )
                    }
                }
            ),
            launchAtLoginIsEnabled: false
        )
        await sut.send(.launchAtLoginToggleSwitched(true))
        #expect(sut.launchAtLoginIsEnabled == false)
    }
}
