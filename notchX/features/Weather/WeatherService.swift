//
//  WeatherService.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Combine
import Defaults
import Foundation
import SwiftUI

enum TemperatureUnit: String, CaseIterable, Identifiable, Defaults.Serializable {
    case celsius, fahrenheit
    var id: String { rawValue }
    var symbol: String { self == .celsius ? "°C" : "°F" }
}

extension Defaults.Keys {
    static let weatherEnabled = Key<Bool>("nx.weatherEnabled", default: false)
    static let weatherCityName = Key<String>("nx.weatherCityName", default: "")
    static let weatherLatitude = Key<Double?>("nx.weatherLatitude", default: nil)
    static let weatherLongitude = Key<Double?>("nx.weatherLongitude", default: nil)
    static let weatherUnit = Key<TemperatureUnit>("nx.weatherUnit", default: Locale.current.measurementSystem == .us ? .fahrenheit : .celsius)
}

struct WeatherPlace: Identifiable, Decodable, Hashable {
    let id: Int
    let name: String
    let latitude: Double
    let longitude: Double
    let country: String?
    let admin1: String?

    var label: String { [name, admin1, country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ") }
}

struct WeatherSnapshot: Equatable {
    struct Day: Equatable, Identifiable {
        let date: Date
        let high: Double
        let low: Double
        let code: Int
        var id: Date { date }
    }

    let temperature: Double
    let code: Int
    let isDay: Bool
    let days: [Day]
    let fetchedAt: Date
}

@MainActor
final class WeatherService: ObservableObject {
    static let shared = WeatherService()

    @Published private(set) var snapshot: WeatherSnapshot?
    @Published private(set) var lastError: String?

    private var timer: AnyCancellable?
    private var observer: AnyCancellable?
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral // no cookies, no disk cache
        config.timeoutIntervalForRequest = 15
        config.httpShouldSetCookies = false
        return URLSession(configuration: config)
    }()

    private init() {
        observer = Defaults.publisher(keys: .weatherEnabled, .weatherLatitude, .weatherLongitude, .weatherUnit)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.reschedule() }
    }

    private func reschedule() {
        timer?.cancel()
        timer = nil
        guard Defaults[.weatherEnabled], Defaults[.weatherLatitude] != nil else {
            snapshot = nil
            return
        }
        Task { await refresh() }
        timer = Timer.publish(every: 30 * 60, tolerance: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in Task { await self?.refresh() } }
    }

    func refresh() async {
        guard Defaults[.weatherEnabled],
              let lat = Defaults[.weatherLatitude], let lon = Defaults[.weatherLongitude] else { return }
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            .init(name: "latitude", value: String(format: "%.2f", lat)),
            .init(name: "longitude", value: String(format: "%.2f", lon)),
            .init(name: "current", value: "temperature_2m,weather_code,is_day"),
            .init(name: "daily", value: "temperature_2m_max,temperature_2m_min,weather_code"),
            .init(name: "forecast_days", value: "4"),
            .init(name: "timezone", value: "auto"),
            .init(name: "temperature_unit", value: Defaults[.weatherUnit] == .fahrenheit ? "fahrenheit" : "celsius"),
        ]
        do {
            let (data, response) = try await session.data(from: components.url!)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let decoded = try JSONDecoder().decode(ForecastResponse.self, from: data)
            snapshot = decoded.snapshot
            lastError = nil
        } catch {
            lastError = String(localized: "Couldn't load weather.")
        }
    }

    /// Looks up cities by name for the settings search field.
    func searchPlaces(_ query: String) async -> [WeatherPlace] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            .init(name: "name", value: String(trimmed.prefix(80))),
            .init(name: "count", value: "6"),
            .init(name: "language", value: Locale.current.language.languageCode?.identifier ?? "en"),
        ]
        guard let url = components.url,
              let (data, _) = try? await session.data(from: url),
              let result = try? JSONDecoder().decode(GeocodingResponse.self, from: data) else { return [] }
        return result.results ?? []
    }

    func select(_ place: WeatherPlace) {
        Defaults[.weatherCityName] = place.name
        // Rounded: city-level precision is all weather needs.
        Defaults[.weatherLatitude] = (place.latitude * 100).rounded() / 100
        Defaults[.weatherLongitude] = (place.longitude * 100).rounded() / 100
    }

    // MARK: Presentation

    static func symbol(for code: Int, isDay: Bool = true) -> String {
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    static func description(for code: Int) -> String {
        switch code {
        case 0: return String(localized: "Clear")
        case 1: return String(localized: "Mostly clear")
        case 2: return String(localized: "Partly cloudy")
        case 3: return String(localized: "Cloudy")
        case 45, 48: return String(localized: "Fog")
        case 51...57: return String(localized: "Drizzle")
        case 61...67: return String(localized: "Rain")
        case 71...77: return String(localized: "Snow")
        case 80...82: return String(localized: "Showers")
        case 85, 86: return String(localized: "Snow showers")
        case 95...99: return String(localized: "Thunderstorm")
        default: return "—"
        }
    }

    static func format(_ temperature: Double) -> String { "\(Int(temperature.rounded()))°" }
}

// MARK: - API models

private struct GeocodingResponse: Decodable {
    let results: [WeatherPlace]?
}

private struct ForecastResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let weather_code: Int
        let is_day: Int
    }

    struct Daily: Decodable {
        let time: [String]
        let temperature_2m_max: [Double]
        let temperature_2m_min: [Double]
        let weather_code: [Int]
    }

    let current: Current
    let daily: Daily

    var snapshot: WeatherSnapshot {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let count = min(daily.time.count, daily.temperature_2m_max.count, daily.temperature_2m_min.count, daily.weather_code.count)
        let days = (0..<count).compactMap { i -> WeatherSnapshot.Day? in
            guard let date = formatter.date(from: daily.time[i]) else { return nil }
            return .init(date: date, high: daily.temperature_2m_max[i], low: daily.temperature_2m_min[i], code: daily.weather_code[i])
        }
        return WeatherSnapshot(temperature: current.temperature_2m, code: current.weather_code,
                               isDay: current.is_day == 1, days: days, fetchedAt: Date())
    }
}

// MARK: - Views

/// Small "☀ 18°" chip for the notch header.
struct WeatherChip: View {
    @ObservedObject private var weather = WeatherService.shared
    @Default(.weatherCityName) private var city

    var body: some View {
        if let snapshot = weather.snapshot {
            HStack(spacing: 4) {
                Image(systemName: WeatherService.symbol(for: snapshot.code, isDay: snapshot.isDay))
                    .symbolRenderingMode(.multicolor)
                Text(WeatherService.format(snapshot.temperature))
                    .monospacedDigit()
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 6)
            .help("\(city): \(WeatherService.description(for: snapshot.code))")
        }
    }
}
