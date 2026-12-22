//
//  WeatherBarItem.swift
//  Toque
//
//  Created by Daniel Apatin on 18.04.2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Cocoa
import CoreLocation

class WeatherBarItem: CustomButtonTouchBarItem, CLLocationManagerDelegate {
    private var request: URLSessionDataTask?
    private let activity: NSBackgroundActivityScheduler
    private var units: String
    private var api_key: String
    private var units_str = "°F"
    private var location: CLLocation?
    private let iconsImages = ["01d": "☀️", "01n": "☀️", "02d": "⛅️", "02n": "⛅️", "03d": "☁️", "03n": "☁️", "04d": "☁️", "04n": "☁️", "09d": "⛅️", "09n": "⛅️", "10d": "🌦", "10n": "🌦", "11d": "🌩", "11n": "🌩", "13d": "❄️", "13n": "❄️", "50d": "🌫", "50n": "🌫"]
    private let iconsText = ["01d": "☀", "01n": "☀", "02d": "☁", "02n": "☁", "03d": "☁", "03n": "☁", "04d": "☁", "04n": "☁", "09d": "☂", "09n": "☂", "10d": "☂", "10n": "☂", "11d": "☈", "11n": "☈", "13d": "☃", "13n": "☃", "50d": "♨", "50n": "♨"]
    private var iconsSource: Dictionary<String, String>

    private let manager = CLLocationManager()
    private let retry = NetworkRetry()

    init(identifier: NSTouchBarItem.Identifier, interval: TimeInterval, units: String, api_key: String, icon_type: String? = "text") {
        activity = NSBackgroundActivityScheduler(identifier: "\(identifier.rawValue).updatecheck")
        activity.interval = interval
        self.units = units
        self.api_key = api_key.trimmingCharacters(in: .whitespaces)

        if self.units == "metric" {
            units_str = "°C"
        }

        if self.units == "imperial" {
            units_str = "°F"
        }

        // Both modes now show the outline weather icons. "images" used to mean colour emoji and "text" plain
        // Unicode glyphs; the mode only decides which of the two serves as fallback when an icon is missing.
        iconsSource = icon_type == "images" ? iconsImages : iconsText

        super.init(identifier: identifier, title: "⏳")
        showLoadingPlaceholder()

        activity.repeats = true
        activity.qualityOfService = .utility
        activity.schedule { [weak self] (completion: NSBackgroundActivityScheduler.CompletionHandler) in
            DispatchQueue.main.async { [weak self] in
                self?.manager.startUpdatingLocation()
                self?.updateWeather()
            }
            completion(.finished)
        }

        defaultTap = { [weak self] in self?.defaultTapAction() }

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        showsPermission(manager.authorizationStatus)
        manager.startUpdatingLocation()
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc func updateWeather() {
        guard let location, let url = Self.weatherURL(latitude: location.coordinate.latitude,
                                                      longitude: location.coordinate.longitude, units: units, key: api_key) else { return }
        request?.cancel()
        request = URLSession.shared.dataTask(with: URLRequest(url: url)) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.retry.schedule(after: error) { [weak self] in self?.updateWeather() }
                    return
                }
                guard let data else { return }
                guard let reading = Self.reading(in: data) else {
                    if Self.refusesKey(data) { self.title = L10n.tr("wrong API key") }
                    return
                }
                let glyph = reading.icon.flatMap { self.iconsSource[$0] }
                self.setWeather(icon: glyph == nil ? nil : reading.icon, fallback: glyph ?? "", temperature: "\(reading.temperature)\(self.units_str)")
            }
        }

        request?.resume()
    }

    /// Where the numbers come from: OpenWeather with a key, Open-Meteo, which needs none, without one.
    private static func usesOpenMeteo(key: String) -> Bool {
        key.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// The current weather, with the preset's units and key escaped (a stray space must not stop Toque). The place
    /// goes with two decimals, about a kilometre: enough for the weather, and not where exactly you are.
    static func weatherURL(latitude: Double, longitude: Double, units: String, key: String) -> URL? {
        let latitude = String(format: "%.2f", latitude), longitude = String(format: "%.2f", longitude)
        var components: URLComponents?
        if usesOpenMeteo(key: key) {
            components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
            components?.queryItems = [URLQueryItem(name: "latitude", value: latitude), URLQueryItem(name: "longitude", value: longitude),
                                      URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
                                      URLQueryItem(name: "temperature_unit", value: units == "metric" ? "celsius" : "fahrenheit")]
        } else {
            components = URLComponents(string: "https://api.openweathermap.org/data/2.5/weather")
            components?.queryItems = [URLQueryItem(name: "lat", value: latitude), URLQueryItem(name: "lon", value: longitude),
                                      URLQueryItem(name: "units", value: units), URLQueryItem(name: "appid", value: key)]
        }
        return components?.url
    }

    /// The temperature and OpenWeather's icon code in either answer, or nil without a temperature (a wrong key
    /// gives {"cod": 401, …}). An empty or odd "weather" list just leaves the icon out.
    static func reading(in data: Data) -> (temperature: Int, icon: String?)? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let current = json["current"] as? [String: Any]
        guard let temperature = (json["main"] as? [String: Any])?["temp"] as? Double ?? current?["temperature_2m"] as? Double,
              abs(temperature) < 1000 else { return nil }
        var icon = ((json["weather"] as? [Any])?.first as? [String: Any])?["icon"] as? String
        if let code = current?["weather_code"] as? Int {
            icon = openWeatherIcon(weatherCode: code, day: current?["is_day"] as? Int != 0)
        }
        return (Int(temperature.rounded(.towardZero)), icon)
    }

    /// OpenWeather's icon code for the WMO weather code Open-Meteo gives.
    static func openWeatherIcon(weatherCode: Int, day: Bool) -> String? {
        let kind: String
        switch weatherCode {
        case 0, 1: kind = "01"
        case 2: kind = "02"
        case 3: kind = "04"
        case 45, 48: kind = "50"
        case 51...57, 80: kind = "09"
        case 61...67, 81, 82: kind = "10"
        case 71...77, 85, 86: kind = "13"
        case 95...99: kind = "11"
        default: return nil
        }
        return kind + (day ? "d" : "n")
    }

    /// OpenWeather does not know the key: mistyped, or made less than a couple of hours ago.
    static func refusesKey(_ data: Data) -> Bool {
        let code = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["cod"]
        return code as? Int == 401 || code as? String == "401"
    }

    func defaultTapAction() {
        guard let url = URL(string: Self.usesOpenMeteo(key: api_key) ? "https://open-meteo.com/" : "https://openweathermap.org/") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Without the Mac's location there is no weather to ask for: say so instead of an hourglass for ever.
    private func showsPermission(_ status: CLAuthorizationStatus) {
        if status == .denied || status == .restricted { title = L10n.tr("location is off") }
    }

    /// Shows the matching outline icon, with the mode's old glyph or emoji as fallback while that icon
    /// asset is missing.
    func setWeather(icon: String?, fallback: String, temperature: String) {
        if let icon = icon, let name = IconLibrary.weatherIcon(openWeatherCode: icon) {
            attributedTitle = IconLibrary.title(icon: name, fallbackText: fallback, text: " " + temperature)
        } else {
            title = "\(fallback) \(temperature)"
        }
    }

    func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // One position per turn is enough: left on, it kept the Mac locating itself for as long as Toque was open.
        manager.stopUpdatingLocation()
        guard let latest = locations.last else { return }
        let moved = location.map { latest.distance(from: $0) > 5000 } ?? true
        location = latest
        if moved { updateWeather() }
    }

    func locationManager(_: CLLocationManager, didFailWithError error: Error) {
        print(error)
    }

    func locationManager(_: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        showsPermission(status)
        // Allowed only now, in System Settings.
        if status != .denied, status != .restricted, location == nil { manager.startUpdatingLocation() }
    }

    deinit {
        request?.cancel()
        manager.stopUpdatingLocation()
        activity.invalidate()
    }
}
