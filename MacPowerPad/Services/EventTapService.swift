import Cocoa
import ApplicationServices

var eventTap: CFMachPort?

func startEventTap() -> Bool {
    let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
                                .rightMouseDown, .rightMouseUp, .rightMouseDragged, .scrollWheel]
    var mask: CGEventMask = 0
    for t in types { mask |= (1 << CGEventMask(t.rawValue)) }
    mask |= (1 << CGEventMask(NSEvent.EventType.pressure.rawValue))
    let cb: CGEventTapCallBack = { _, type, event, _ in
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if type == .leftMouseDown { Engine.shared.setMouseButton(down: true) }
        else if type == .leftMouseUp { Engine.shared.setMouseButton(down: false) }
        else if type.rawValue == NSEvent.EventType.pressure.rawValue {
            let stage = event.getIntegerValueField(.mouseEventPressure)
            if let nsEv = NSEvent(cgEvent: event), nsEv.stage >= 2 {
                Engine.shared.setForcePressed(true)
            } else if stage == 0 {
                Engine.shared.setForcePressed(false)
            }
        }
        return Engine.shared.shouldSwallowMouse() ? nil : Unmanaged.passUnretained(event)
    }
    guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                      options: .defaultTap, eventsOfInterest: mask,
                                      callback: cb, userInfo: nil) else { return false }
    eventTap = tap
    let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    return true
}
