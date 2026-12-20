//
//  SystemVolumeController.swift
//  LyricBar
//
//  职责：系统输出音量双向桥接（CoreAudio，纯系统框架）。
//  - 读取默认输出设备及其音量标量（kAudioDevicePropertyVolumeScalar）；
//  - 监听默认输出设备切换与音量变化，回调给 PlaybackModule 刷新 UI；
//  - 应用内拖动音量时直接写入系统输出音量；
//  - 对不支持软件音量的设备（如部分 HDMI / 数字输出）安全返回不可用，由上层回退应用内音量。
//

import Foundation
import CoreAudio

final class SystemVolumeController {
    /// 调用的闭包始终在主线程：初始化读取、外部系统音量变化、本地写入回调。
    var onChange: ((Float) -> Void)?

    private(set) var currentVolume: Float?
    private(set) var outputDeviceName: String?
    private var defaultDeviceID: AudioDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var isStarted = false

    private var defaultDeviceAddress = SystemVolumeController.address(kAudioHardwarePropertyDefaultOutputDevice)
    private var defaultDeviceListenerBlock: AudioObjectPropertyListenerBlock?
    private var deviceListeners: [(deviceID: AudioDeviceID, address: AudioObjectPropertyAddress, block: AudioObjectPropertyListenerBlock)] = []

    private static let outputScope = kAudioDevicePropertyScopeOutput
    private static let mainElement = kAudioObjectPropertyElementMain

    /// 纯函数：把任意浮点音量钳制到 0…1，便于独立自测。
    static func clamped(_ value: Float) -> Float {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    var isAvailable: Bool { currentVolume != nil }

    // MARK: - 生命周期

    func start() {
        guard !isStarted else { return }
        isStarted = true
        installDefaultDeviceListener()
        switchToDefaultOutputDevice(notify: true)
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false
        if let block = defaultDeviceListenerBlock {
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject),
                &defaultDeviceAddress,
                DispatchQueue.main,
                block
            )
            defaultDeviceListenerBlock = nil
        }
        removeDeviceListeners()
        defaultDeviceID = AudioDeviceID(kAudioObjectUnknown)
        currentVolume = nil
        outputDeviceName = nil
    }

    deinit {
        if let block = defaultDeviceListenerBlock {
            var address = defaultDeviceAddress
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                DispatchQueue.main,
                block
            )
        }
        for listener in deviceListeners {
            var address = listener.address
            AudioObjectRemovePropertyListenerBlock(
                listener.deviceID,
                &address,
                DispatchQueue.main,
                listener.block
            )
        }
    }

    /// 写入系统输出音量；成功返回 true，设备不支持可写音量时返回 false。
    @discardableResult
    func setVolume(_ value: Float) -> Bool {
        guard isStarted, defaultDeviceID != AudioObjectID(kAudioObjectUnknown) else { return false }
        let target = Self.clamped(value)
        let elements = volumeElements(for: defaultDeviceID)
        guard !elements.isEmpty else { return false }

        var didWrite = false
        for element in elements {
            if writeScalar(deviceID: defaultDeviceID, element: element, value: target) {
                didWrite = true
            }
        }
        guard didWrite else { return false }

        let previous = currentVolume
        currentVolume = target
        if let previous {
            if abs(previous - target) > 0.001 { onChange?(target) }
        } else {
            onChange?(target)
        }
        return true
    }

    // MARK: - 默认输出设备

    private func installDefaultDeviceListener() {
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async { [weak self] in
                self?.switchToDefaultOutputDevice(notify: true)
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultDeviceAddress,
            DispatchQueue.main,
            block
        )
        if status == noErr {
            defaultDeviceListenerBlock = block
        }
    }

    private func switchToDefaultOutputDevice(notify: Bool) {
        removeDeviceListeners()
        guard let deviceID = Self.defaultOutputDeviceID() else {
            defaultDeviceID = AudioDeviceID(kAudioObjectUnknown)
            outputDeviceName = nil
            let hadVolume = currentVolume != nil
            currentVolume = nil
            _ = hadVolume
            return
        }

        defaultDeviceID = deviceID
        outputDeviceName = Self.deviceName(for: deviceID)

        let elements = volumeElements(for: deviceID)
        for element in elements {
            let address = Self.address(
                kAudioDevicePropertyVolumeScalar,
                scope: Self.outputScope,
                element: element
            )
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                DispatchQueue.main.async { [weak self] in
                    self?.handleVolumePropertyChanged()
                }
            }
            var mutableAddress = address
            let status = AudioObjectAddPropertyListenerBlock(
                deviceID,
                &mutableAddress,
                DispatchQueue.main,
                block
            )
            if status == noErr {
                deviceListeners.append((deviceID, address, block))
            }
        }

        let volume = readVolume(for: deviceID)
        currentVolume = volume
        if notify, let volume {
            onChange?(volume)
        }
    }

    private func removeDeviceListeners() {
        for listener in deviceListeners {
            var address = listener.address
            AudioObjectRemovePropertyListenerBlock(
                listener.deviceID,
                &address,
                DispatchQueue.main,
                listener.block
            )
        }
        deviceListeners.removeAll()
    }

    private func handleVolumePropertyChanged() {
        guard defaultDeviceID != AudioObjectID(kAudioObjectUnknown),
              let newVolume = readVolume(for: defaultDeviceID) else { return }
        let previous = currentVolume
        currentVolume = newVolume
        if let previous {
            if abs(previous - newVolume) > 0.001 { onChange?(newVolume) }
        } else {
            onChange?(newVolume)
        }
    }

    // MARK: - CoreAudio 读写

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    private static func defaultOutputDeviceID() -> AudioDeviceID? {
        var address = address(kAudioHardwarePropertyDefaultOutputDevice)
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != AudioObjectID(kAudioObjectUnknown) else { return nil }
        return deviceID
    }

    private static func deviceName(for deviceID: AudioDeviceID) -> String? {
        var address = address(kAudioObjectPropertyName)
        var cfName: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &cfName) { pointer in
            AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, pointer)
        }
        guard status == noErr, let cfName else { return nil }
        return cfName.takeRetainedValue() as String
    }

    private func volumeElements(for deviceID: AudioDeviceID) -> [AudioObjectPropertyElement] {
        let main = Self.mainElement
        if Self.hasVolumeScalar(deviceID: deviceID, element: main) {
            return [main]
        }
        let count = min(Self.outputChannelCount(for: deviceID), 8)
        guard count > 0 else { return [] }
        return (1...count)
            .map { AudioObjectPropertyElement($0) }
            .filter { Self.hasVolumeScalar(deviceID: deviceID, element: $0) }
    }

    private func readVolume(for deviceID: AudioDeviceID) -> Float? {
        let elements = volumeElements(for: deviceID)
        for element in elements {
            if let value = Self.readScalar(deviceID: deviceID, element: element) {
                return value
            }
        }
        return nil
    }

    private static func hasVolumeScalar(deviceID: AudioDeviceID, element: AudioObjectPropertyElement) -> Bool {
        var address = address(kAudioDevicePropertyVolumeScalar, scope: outputScope, element: element)
        return AudioObjectHasProperty(deviceID, &address)
    }

    private static func readScalar(deviceID: AudioDeviceID, element: AudioObjectPropertyElement) -> Float? {
        var address = address(kAudioDevicePropertyVolumeScalar, scope: outputScope, element: element)
        guard AudioObjectHasProperty(deviceID, &address) else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &value)
        guard status == noErr else { return nil }
        return clamped(Float(value))
    }

    private func writeScalar(deviceID: AudioDeviceID, element: AudioObjectPropertyElement, value: Float) -> Bool {
        var address = Self.address(kAudioDevicePropertyVolumeScalar, scope: Self.outputScope, element: element)
        guard AudioObjectHasProperty(deviceID, &address) else { return false }
        var settable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr, settable.boolValue else {
            return false
        }
        var scalar = Float32(Self.clamped(value))
        let size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &scalar) == noErr
    }

    private static func outputChannelCount(for deviceID: AudioDeviceID) -> Int {
        var address = address(
            kAudioDevicePropertyStreamConfiguration,
            scope: outputScope,
            element: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr, size > 0 else {
            return 0
        }
        let rawPointer = UnsafeMutableRawPointer.allocate(
            byteCount: Int(size),
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { rawPointer.deallocate() }
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, rawPointer) == noErr else {
            return 0
        }
        let bufferList = UnsafeMutableAudioBufferListPointer(
            rawPointer.assumingMemoryBound(to: AudioBufferList.self)
        )
        return bufferList.reduce(0) { $0 + Int($1.mNumberChannels) }
    }
}