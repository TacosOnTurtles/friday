import Foundation
import StarUI
import Testing
@testable import FridayUI

private func day(_ month: Int) -> Date { Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: month, day: 15))! }

@Test func eachSeasonHasItsWeather() {
    #expect((1...12).map { Weather.season(day($0), region: "IN") } == [.snow, .snow, .blossom, .blossom, .blossom, .sun, .sun, .sun, .autumn, .autumn, .autumn, .snow])
    // In Australia it is summer in January.
    #expect(Weather.season(day(1), region: "AU") == .sun && Weather.season(day(7), region: "AU") == .snow && Weather.season(day(4), region: "NZ") == .autumn)
    #expect(Weather.season(day(12), region: nil) == .snow)
}

@Test func everyWeatherCanBePickedAndNoneIsCalm() {
    for weather in Weather.allCases { #expect(Settings.Air(rawValue: weather.rawValue)?.weather == weather) }
    #expect(Settings.Air.none.weather == nil && Settings.Air.season.weather != nil)
}

@Test func whatYouChoseForSnowIsKept() {
    func read(_ text: String) -> Settings { Settings.read(Data(text.utf8)) }
    #expect(read(#"{"snow": "never", "glass": true}"#).weather == .none && read(#"{"snow": "never", "glass": true}"#).glass)
    #expect(read(#"{"snow": "always"}"#).weather == .snow && read(#"{"snow": "winter"}"#).weather == .season && read("{}").weather == .season)
    #expect(read(#"{"snow": "always", "weather": "rain"}"#).weather == .rain)
}
