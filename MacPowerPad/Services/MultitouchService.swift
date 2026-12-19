import Foundation

typealias MTContactCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
typealias MTCreateListFn = @convention(c) () -> Unmanaged<CFArray>?
typealias MTRegisterFn   = @convention(c) (UnsafeMutableRawPointer, MTContactCallback) -> Void
typealias MTStartFn      = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void

let touchCallback: MTContactCallback = { _, data, count, _, _ in
    guard let data = data, count > 0 else {
        Engine.shared.handle([], time: Date.timeIntervalSinceReferenceDate)
        return 0
    }
    let ptr = data.assumingMemoryBound(to: MTTouch.self)
    var points: [TouchPoint] = []
    for i in 0..<Int(count) {
        let t = ptr[i]
        if t.state == 4 {              // 4 = finger touching the surface
            points.append(TouchPoint(id: t.identifier, x: t.posX, y: t.posY))
        }
    }
    Engine.shared.handle(points, time: Date.timeIntervalSinceReferenceDate)
    return 0
}

func startMultitouch() -> Bool {
    guard let h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
          let c = dlsym(h, "MTDeviceCreateList"),
          let r = dlsym(h, "MTRegisterContactFrameCallback"),
          let s = dlsym(h, "MTDeviceStart") else { return false }
    let create = unsafeBitCast(c, to: MTCreateListFn.self)
    let register = unsafeBitCast(r, to: MTRegisterFn.self)
    let start = unsafeBitCast(s, to: MTStartFn.self)
    guard let list = create()?.takeRetainedValue() else { return false }
    for i in 0..<CFArrayGetCount(list) {
        guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
        let dev = UnsafeMutableRawPointer(mutating: raw)
        register(dev, touchCallback)
        start(dev, 0)
    }
    return CFArrayGetCount(list) > 0
}
