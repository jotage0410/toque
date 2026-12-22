//
//  CurrencyBarItem.swift
//  Toque
//
//  Created by Daniel Apatin on 18.04.2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Cocoa
import CoreLocation

class CurrencyBarItem: CustomButtonTouchBarItem {
    private var request: URLSessionDataTask?
    private let retry = NetworkRetry()
    private let activity: NSBackgroundActivityScheduler
    private var prefix: String
    private var postfix: String
    private var from: String
    private var to: String
    private var decimal: Int
    private var decimalValue: Float32!
    private var decimalString: String!
    private var oldValue: Float32!
    private var full: Bool = false

    private let currencies = [
        "USD": "$",
        "EUR": "€",
        "RUB": "₽",
        "JPY": "¥",
        "GBP": "₤",
        "CAD": "$",
        "KRW": "₩",
        "CNY": "¥",
        "AUD": "$",
        "BRL": "R$",
        "IDR": "Rp",
        "MXN": "$",
        "SGD": "$",
        "BTC": "฿",
        "LTC": "Ł",
        "ETH": "Ξ",
        "SOL": "◎",
        "DOT": "●",
        "DOGE": "Ð",
        "XMR": "ɱ",
        "ADA": "₳",
        "PLN": "zł",
        "UAH": "₴",
    ]
    private let decimals = [
        "USD": 4,
        "EUR": 4,
        "RUB": 2,
        "JPY": 2,
        "GBP": 4,
        "CAD": 4,
        "KRW": 4,
        "CNY": 4,
        "AUD": 4,
        "BRL": 4,
        "IDR": 1,
        "MXN": 2,
        "SGD": 4,
        "CHF": 4,
        "BTC": 3,
        "LTC": 2,
        "ETH": 2,
        "DOT": 3,
        "DOGE": 4,
        "ADA": 3,
        "USDT": 3
    ]

    init(identifier: NSTouchBarItem.Identifier, interval: TimeInterval, from: String, to: String, full: Bool) {
        activity = NSBackgroundActivityScheduler(identifier: "\(identifier.rawValue).updatecheck")
        activity.interval = interval
        self.from = from
        self.to = to
        self.full = full

        if let prefix = currencies[from] {
            self.prefix = prefix
        } else {
            prefix = from
        }

        if let postfix = currencies[to] {
            self.postfix = postfix
        } else {
            postfix = to
        }

        
        if let decimal = decimals[to] {
            self.decimal = decimal
        } else {
            decimal = 2
        }
        
        
        super.init(identifier: identifier, title: "⏳")
        showLoadingPlaceholder()

        activity.repeats = true
        activity.qualityOfService = .utility
        activity.schedule { [weak self] (completion: NSBackgroundActivityScheduler.CompletionHandler) in
            DispatchQueue.main.async { [weak self] in
                self?.updateCurrency()
            }
            completion(.finished)
        }
        updateCurrency()
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc func updateCurrency() {
        guard let url = Self.ratesURL(from: from) else { return }

        request?.cancel()
        request = URLSession.shared.dataTask(with: URLRequest(url: url)) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.retry.schedule(after: error) { [weak self] in self?.updateCurrency() }
                } else if let data, let value = Self.rate(in: data, to: self.to) {
                    self.setCurrency(value: value)
                } else if let data, self.oldValue == nil, let unknown = Self.unknownCode(in: data, from: self.from, to: self.to) {
                    self.title = unknown + "?"
                }
            }
        }

        request?.resume()
    }

    /// Coinbase's exchange rates for `from`, with the code escaped: a preset's "BTC " must not stop Toque.
    static func ratesURL(from: String) -> URL? {
        var components = URLComponents(string: "https://api.coinbase.com/v2/exchange-rates")
        components?.queryItems = [URLQueryItem(name: "currency", value: from.trimmingCharacters(in: .whitespaces))]
        return components?.url
    }

    /// The code Coinbase does not know, when that is why there is no rate: "DOLAR" is not a currency code.
    static func unknownCode(in data: Data, from: String, to: String) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let rates = (json["data"] as? [String: Any])?["rates"] as? [String: Any] {
            let wanted = to.trimmingCharacters(in: .whitespaces)
            return rates[wanted] == nil ? wanted : nil
        }
        return (json["error"] as? String)?.contains("currency") == true ? from : nil
    }

    /// The rate to `to` in Coinbase's answer, or nil when the answer is anything else (an error, a page, a list).
    static func rate(in data: Data, to: String) -> Float32? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rates = (json["data"] as? [String: Any])?["rates"] as? [String: Any],
              let rate = rates[to.trimmingCharacters(in: .whitespaces)] as? String else { return nil }
        return Float32(rate)
    }

    func setCurrency(value: Float32) {
        var color = NSColor.white

        if let oldValue = self.oldValue {
            if oldValue < value {
                color = NSColor.green
            } else if oldValue > value {
                color = NSColor.red
            }
        }

        oldValue = value
        decimalValue  = (value * pow(10,Float(decimal))).rounded() / pow(10,Float(decimal))
        decimalString = String(decimalValue)

        var title = ""
        if full {
            title = String(format: "%@%@‣%@", prefix, postfix, decimalString)
        } else {
            title = String(format: "%@%.2f", prefix, value)
        }

        let regularFont = attributedTitle.attribute(.font, at: 0, effectiveRange: nil) as? NSFont ?? NSFont.systemFont(ofSize: 15)
        let newTitle = NSMutableAttributedString(string: title as String, attributes: [.foregroundColor: color, .font: regularFont, .baselineOffset: 1])
        newTitle.setAlignment(.center, range: NSRange(location: 0, length: title.count))
        attributedTitle = newTitle
    }
    
    deinit {
        request?.cancel()
        activity.invalidate()
    }
}
