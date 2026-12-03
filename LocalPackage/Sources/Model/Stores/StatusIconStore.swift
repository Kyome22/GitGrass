/*
 StatusIconStore.swift
 Model

 Created by Takuto Nakamura on 2024/11/24.
 Copyright 2022 Takuto Nakamura

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

 http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
*/

import DataSource
import Observation

@MainActor @Observable
public final class StatusIconStore: Composable {
    private let appStateClient: AppStateClient
    private let distributedNotificationClient: DistributedNotificationClient
    private let userDefaultsRepository: UserDefaultsRepository
    private let contributionService: ContributionService
    private let logService: LogService

    @ObservationIgnored private var task: Task<Void, Never>?

    public var imageProperties: ImageProperties
    public let action: (Action) async -> Void

    public var pastYearData: [[DayData]] {
        imageProperties.dayData
    }

    public var pastFiveWeeksData: [[DayData]] {
        imageProperties.dayData.suffix(5).map(\.self)
    }

    public var pastSevenDaysData: [DayData] {
        imageProperties.dayData.flatMap(\.self).suffix(7).map(\.self)
    }

    public init(
        _ appDependencies: AppDependencies,
        imageProperties: ImageProperties = .default,
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.appStateClient = appDependencies.appStateClient
        self.distributedNotificationClient = appDependencies.distributedNotificationClient
        self.userDefaultsRepository = .init(appDependencies.userDefaultsClient)
        self.contributionService = .init(appDependencies)
        self.logService = .init(appDependencies)
        self.imageProperties = imageProperties
        self.action = action
    }

    deinit {
        task?.cancel()
    }

    public func reduce(_ action: Action) async {
        switch action {
        case let .viewAppeared(screenName):
            logService.notice(.screenView(name: screenName))
            if let latestImageProperties = appStateClient.withLock(\.imageProperties.latestValue) {
                imageProperties = latestImageProperties
            }
            task?.cancel()
            task = Task { [weak self, appStateClient, distributedNotificationClient] in
                await withTaskGroup(of: Void.self) { group in
                    group.addTask { @MainActor @Sendable in
                        let stream = appStateClient.withLock(\.imageProperties.stream)
                        for await value in stream {
                            self?.imageProperties = value
                        }
                    }
                    group.addTask { @MainActor @Sendable in
                        let publisher = distributedNotificationClient.publisher(.appleColorPreferencesChanged)
                        for await _ in publisher.values {
                            guard let self else { continue }
                            self.imageProperties = self.imageProperties
                        }
                    }
                }
            }
            await contributionService.fetchContributions()

        case .viewDisappeared:
            task?.cancel()
            task = nil
        }
    }

    public enum Action: Sendable {
        case viewAppeared(String)
        case viewDisappeared
    }
}
