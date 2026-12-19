import Foundation

struct MTTouch {                       // matches the C layout (96 bytes)
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var fingerId: Int32
    var handId: Int32
    var posX: Float, posY: Float       // normalized 0...1 (y: 0 = bottom)
    var velX: Float, velY: Float
    var size: Float
    var pressure: Int32
    var angle: Float
    var major: Float
    var minor: Float
    var absPosX: Float, absPosY: Float, absVelX: Float, absVelY: Float
    var zero1: Int32
    var zero2: Int32
    var density: Float
}

struct TouchPoint {
    let id: Int32
    let x: Float
    let y: Float
}
