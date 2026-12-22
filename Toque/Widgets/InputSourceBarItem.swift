//
//  InputSourceBarItem.swift
//  Toque
//
//  Created by Daniel Apatin on 22.04.2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Carbon
import Cocoa

class InputSourceBarItem: CustomButtonTouchBarItem {
    fileprivate var notificationCenter: CFNotificationCenter
    let buttonSize = NSSize(width: 21, height: 21)

    init(identifier: NSTouchBarItem.Identifier) {
        notificationCenter = CFNotificationCenterGetDistributedCenter()
        super.init(identifier: identifier, title: "⏳")
        showLoadingPlaceholder()

        observeIputSourceChangedNotification()
        textInputSourceDidChange()
        
        actions.append(ItemAction(trigger: .singleTap) { [weak self] in
            self?.switchInputSource()
        })
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        CFNotificationCenterRemoveEveryObserver(notificationCenter, UnsafeRawPointer(Unmanaged.passUnretained(self).toOpaque()))
    }

    @objc public func textInputSourceDidChange() {
        let currentSource = TISCopyCurrentKeyboardInputSource().takeRetainedValue()

        var iconImage: NSImage?

        if let imageURL = currentSource.iconImageURL,
            let image = NSImage(contentsOf: imageURL) {
            iconImage = image
        } else if let iconRef = currentSource.iconRef {
            iconImage = AMR_NSImageFromIconRef(iconRef) // ObjC wrapper, see AMR_ANSIEscapeHelper.h
        }

        if let iconImage = iconImage {
            iconImage.size = buttonSize
            image = iconImage
            title = ""
        } else {
            title = currentSource.name
        }
    }

    /// The source after the current one, back to the first at the end. Nil when there is no other one.
    static func next(after current: String, in sources: [String]) -> String? {
        guard let index = sources.firstIndex(of: current) else { return sources.first }
        let next = sources[(index + 1) % sources.count]
        return next == current ? nil : next
    }

    @objc private func switchInputSource() {
        let currentSource = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        let inputSourceNSArray = TISCreateInputSourceList(nil, false).takeRetainedValue() as NSArray
        let elements = inputSourceNSArray as! [TISInputSource]

        let inputSources = elements.filter({
            $0.category == TISInputSource.Category.keyboardInputSource && $0.isSelectable
        })

        // It used to take the first source other than the current one, so a third one was never reached.
        let next = Self.next(after: currentSource.id, in: inputSources.map(\.id))
        if let source = inputSources.first(where: { $0.id == next }) {
            TISSelectInputSource(source)
        }
    }

    @objc public func observeIputSourceChangedNotification() {
        let callback: CFNotificationCallback = { _, observer, _, _, _ in
            let mySelf = Unmanaged<InputSourceBarItem>.fromOpaque(observer!).takeUnretainedValue()
            mySelf.textInputSourceDidChange()
        }

        CFNotificationCenterAddObserver(notificationCenter,
                                        UnsafeRawPointer(Unmanaged.passUnretained(self).toOpaque()),
                                        callback,
                                        kTISNotifySelectedKeyboardInputSourceChanged,
                                        nil,
                                        .deliverImmediately)
    }
}

extension TISInputSource {
    enum Category {
        static var keyboardInputSource: String {
            return kTISCategoryKeyboardInputSource as String
        }
    }

    private func getProperty(_ key: CFString) -> AnyObject? {
        let cfType = TISGetInputSourceProperty(self, key)
        if cfType != nil {
            return Unmanaged<AnyObject>.fromOpaque(cfType!).takeUnretainedValue()
        } else {
            return nil
        }
    }

    var id: String {
        return getProperty(kTISPropertyInputSourceID) as! String
    }

    var name: String {
        return getProperty(kTISPropertyLocalizedName) as! String
    }

    var category: String {
        return getProperty(kTISPropertyInputSourceCategory) as! String
    }

    var isSelectable: Bool {
        return getProperty(kTISPropertyInputSourceIsSelectCapable) as! Bool
    }

    var sourceLanguages: [String] {
        return getProperty(kTISPropertyInputSourceLanguages) as! [String]
    }

    var iconImageURL: URL? {
        return getProperty(kTISPropertyIconImageURL) as! URL?
    }

    var iconRef: IconRef? {
        return OpaquePointer(TISGetInputSourceProperty(self, kTISPropertyIconRef)) as IconRef?
    }
}
