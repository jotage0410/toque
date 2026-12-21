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
    private var prev_location: CLLocation!
    private var location: CLLocation!
    private let iconsImages = ["01d": "☀️", "01n": "☀️", "02d": "⛅️", "02n": "⛅️", "03d": "☁️", "03n": "☁️", "04d": "☁️", "04n": "☁️", "09d": "⛅️", "09n": "⛅️", "10d": "🌦", "10n": "🌦", "11d": "🌩", "11n": "🌩", "13d": "❄️", "13n": "❄️", "50d": "🌫", "50n": "🌫"]
    private let iconsText = ["01d": "☀", "01n": "☀", "02d": "☁", "02n": "☁", "03d": "☁", "03n": "☁", "04d": "☁", "04n": "☁", "09d": "☂", "09n": "☂", "10d": "☂", "10n": "☂", "11d": "☈", "11n": "☈", "13d": "☃", "13n": "☃", "50d": "♨", "50n": "♨"]
    private var iconsSource: Dictionary<String, String>

    private var manager: CLLocationManager!

    init(identifier: NSTouchBarItem.Identifier, interval: TimeInterval, units: String, api_key: String, icon_type: String? = "text") {
        activity = NSBackgroundActivityScheduler(identifier: "\(identifier.rawValue).updatecheck")
        activity.interval = interval
        self.units = units
        self.api_key = api_key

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

        let status = CLLocationManager().authorizationStatus
        if status == .restricted || status == .denied {
            print("User permission not given")
            return
        }

        if !CLLocationManager.locationServicesEnabled() {
            print("Location services not enabled")
            return
        }

        activity.repeats = true
        activity.qualityOfService = .utility
        activity.schedule { [weak self] (completion: NSBackgroundActivityScheduler.CompletionHandler) in
            DispatchQueue.main.async { [weak self] in
                self?.updateWeather()
            }
            completion(.finished)
        }
        updateWeather()

        manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.startUpdatingLocation()
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc func updateWeather() {
        if location != nil, let url = Self.weatherURL(latitude: location.coordinate.latitude,
                                                      longitude: location.coordinate.longitude, units: units, key: api_key) {
            request?.cancel()
            request = URLSession.shared.dataTask(with: URLRequest(url: url)) { [weak self] data, _, error in
                guard let self, error == nil, let data, let reading = Self.reading(in: data) else { return }
                var conditionIcon = ""
                var conditionCode: String?
                if let icon = reading.icon, let glyph = self.iconsSource[icon] {
                    conditionIcon = glyph
                    conditionCode = icon
                }
                DispatchQueue.main.async {
                    self.setWeather(icon: conditionCode, fallback: conditionIcon, temperature: "\(reading.temperature)\(self.units_str)")
                }
            }

            request?.resume()
        }
    }

    /// OpenWeather's current weather, with the preset's units and key escaped (a stray space must not stop Toque).
    static func weatherURL(latitude: Double, longitude: Double, units: String, key: String) -> URL? {
        var components = URLComponents(string: "https://api.openweathermap.org/data/2.5/weather")
        components?.queryItems = [URLQueryItem(name: "lat", value: "\(latitude)"), URLQueryItem(name: "lon", value: "\(longitude)"),
                                  URLQueryItem(name: "units", value: units), URLQueryItem(name: "appid", value: key)]
        return components?.url
    }

    /// The temperature and icon code in OpenWeather's answer, or nil without a temperature (a wrong key gives
    /// {"cod": 401, …}). An empty or odd "weather" list just leaves the icon out.
    static func reading(in data: Data) -> (temperature: Int, icon: String?)? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let temperature = (json["main"] as? [String: Any])?["temp"] as? Double, abs(temperature) < 1000 else { return nil }
        let icon = ((json["weather"] as? [Any])?.first as? [String: Any])?["icon"] as? String
        return (Int(temperature.rounded(.towardZero)), icon)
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
        let lastLocation = locations.last!
        location = lastLocation
        if prev_location == nil {
            updateWeather()
        }
        prev_location = lastLocation
    }

    func locationManager(_: CLLocationManager, didFailWithError error: Error) {
        print(error)
    }

    func locationManager(_: CLLocationManager, didChangeAuthorization _: CLAuthorizationStatus) {
//        print("inside didChangeAuthorization ");
        updateWeather()
    }
    
    deinit {
        request?.cancel()
        manager?.stopUpdatingLocation()
        activity.invalidate()
    }
}
