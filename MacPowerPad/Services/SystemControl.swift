import Foundation
import CoreAudio
import CoreGraphics

enum SystemControl {
    private static func outputDevice() -> AudioDeviceID {
        var dev = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
        return dev
    }

    private static func volAddr() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: 0x766D7663 /* 'vmvc' */,
                                   mScope: kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    static func getVolume() -> Float {
        var v: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        var a = volAddr()
        AudioObjectGetPropertyData(outputDevice(), &a, 0, nil, &size, &v)
        return v
    }

    static func setVolume(_ value: Float) {
        var v = max(0, min(1, value))
        var a = volAddr()
        AudioObjectSetPropertyData(outputDevice(), &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
        var mute: UInt32 = v <= 0 ? 1 : 0
        var m = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                           mScope: kAudioDevicePropertyScopeOutput,
                                           mElement: kAudioObjectPropertyElementMain)
        AudioObjectSetPropertyData(outputDevice(), &m, 0, nil, UInt32(MemoryLayout<UInt32>.size), &mute)
    }

    private typealias GetB = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetB = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private static let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)

    private static var display: CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &n)
        return ids.prefix(Int(n)).first(where: { CGDisplayIsBuiltin($0) != 0 }) ?? CGMainDisplayID()
    }

    static func getBrightness() -> Float {
        guard let ds = ds, let f = dlsym(ds, "DisplayServicesGetBrightness") else { return 0.5 }
        var b: Float = 0.5
        _ = unsafeBitCast(f, to: GetB.self)(display, &b)
        return b
    }

    static func setBrightness(_ value: Float) {
        guard let ds = ds, let f = dlsym(ds, "DisplayServicesSetBrightness") else { return }
        _ = unsafeBitCast(f, to: SetB.self)(display, max(0, min(1, value)))
    }
}
