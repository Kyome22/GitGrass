/*
 GeneralSettingsStore.swift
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
public final class GeneralSettingsStore: Composable {
    private let launchAtLoginRepository: LaunchAtLoginRepository
    private let userDefaultsRepository: UserDefaultsRepository
    private let contributionService: ContributionService
    private let logService: LogService

    public var cycle: GGCycle
    public var color: GGColor
    public var style: GGStyle
    public var period: GGPeriod
    public var launchAtLoginIsEnabled: Bool
    public let action: (Action) async -> Void

    public init(
        _ appDependencies: AppDependencies,
        cycle: GGCycle? = nil,
        color: GGColor? = nil,
        style: GGStyle? = nil,
        period: GGPeriod? = nil,
        launchAtLoginIsEnabled: Bool? = nil,
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.launchAtLoginRepository = .init(appDependencies.smAppServiceClient)
        self.userDefaultsRepository = .init(appDependencies.userDefaultsClient)
        self.contributionService = .init(appDependencies)
        self.logService = .init(appDependencies)
        self.cycle = cycle ?? userDefaultsRepository.cycle
        self.color = color ?? userDefaultsRepository.color
        self.style = style ?? userDefaultsRepository.style
        self.period = period ?? userDefaultsRepository.period
        self.launchAtLoginIsEnabled = launchAtLoginIsEnabled ?? launchAtLoginRepository.isEnabled
        self.action = action
    }

    public func reduce(_ action: Action) async {
        switch action {
        case let .viewAppeared(screenName):
            logService.notice(.screenView(name: screenName))
            launchAtLoginIsEnabled = launchAtLoginRepository.isEnabled

        case let .cyclePickerSelected(cycle):
            self.cycle = cycle
            userDefaultsRepository.cycle = cycle
            contributionService.updateCycle()

        case let .colorPickerSelected(color):
            self.color = color
            userDefaultsRepository.color = color
            contributionService.updateImageInfo(with: nil)

        case let .stylePickerSelected(style):
            self.style = style
            userDefaultsRepository.style = style
            contributionService.updateImageInfo(with: nil)

        case let .periodPickerSelected(period):
            self.period = period
            userDefaultsRepository.period = period
            contributionService.updateImageInfo(with: nil)

        case let .launchAtLoginToggleSwitched(isOn):
            switch launchAtLoginRepository.switchStatus(isOn) {
            case .success:
                launchAtLoginIsEnabled = isOn
            case let .failure(.switchFailed(value)):
                launchAtLoginIsEnabled = value
            }
        }
    }

    public enum Action: Sendable {
        case viewAppeared(String)
        case cyclePickerSelected(GGCycle)
        case colorPickerSelected(GGColor)
        case stylePickerSelected(GGStyle)
        case periodPickerSelected(GGPeriod)
        case launchAtLoginToggleSwitched(Bool)
    }
}
