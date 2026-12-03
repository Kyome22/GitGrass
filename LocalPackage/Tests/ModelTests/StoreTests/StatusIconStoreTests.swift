import AllocatedUnfairLock
import Testing

@testable import DataSource
@testable import Model

struct StatusIconStoreTests {
    @MainActor @Test
    func send_viewAppeared_observes_imageProperties_stream() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = StatusIconStore(.testDependencies(appStateClient: .testDependency(appState)))
        await sut.send(.viewAppeared("StatusIconStoreTests"))
        let imageProperties = ImageProperties(
            dayData: DayData.emptyYear,
            color: .greenGrass,
            style: .dot,
            period: .pastSevenDays
        )
        appState.withLock { $0.imageProperties.send(imageProperties) }
        #expect(await waitUntil { sut.imageProperties == imageProperties })
    }

    @MainActor @Test
    func send_viewDisappeared_stops_observing_imageProperties_stream() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let sut = StatusIconStore(.testDependencies(appStateClient: .testDependency(appState)))
        await sut.send(.viewAppeared("StatusIconStoreTests"))
        await sut.send(.viewDisappeared)
        appState.withLock {
            $0.imageProperties.send(.init(
                dayData: DayData.emptyYear,
                color: .greenGrass,
                style: .dot,
                period: .pastSevenDays
            ))
        }
        try? await Task.sleep(for: .milliseconds(50))
        #expect(sut.imageProperties == .default)
    }
}
