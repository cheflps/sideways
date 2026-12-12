import SpriteKit

/// What the player is asking the dog to do this frame.
struct DogInput {
    var left = false
    var right = false
    var jumpHeld = false
    /// Set when jump is first pressed; the dog consumes it.
    var jumpPressed = false

    var move: CGFloat { (right ? 1 : 0) - (left ? 1 : 0) }
}

/// Things that happened during a step, so the scene can add dust and haptics.
struct DogEvents {
    var jumped = false
    var landed = false
    var landingSpeed: CGFloat = 0
}

/// The hero. Drawn from simple shapes for now so the movement can be tuned
/// before real art arrives. All the "feel" numbers live at the top.
final class Dog: SKNode {

    // MARK: Tuning (points and seconds)

    static let runSpeed: CGFloat = 380
    static let groundAccel: CGFloat = 3000
    static let airAccel: CGFloat = 1900
    static let gravity: CGFloat = 2600
    static let fallGravityMultiplier: CGFloat = 1.6
    static let jumpVelocity: CGFloat = 1000
    static let jumpCutMultiplier: CGFloat = 0.45
    static let maxFallSpeed: CGFloat = 1400
    /// Grace period to still jump just after running off a ledge.
    static let coyoteTime: TimeInterval = 0.1
    /// A jump pressed slightly before landing still counts.
    static let jumpBufferTime: TimeInterval = 0.12

    static let bodySize = CGSize(width: 54, height: 48)
    /// Distance from the dog's origin down to the bottom of its paws.
    static let footOffset: CGFloat = 24

    // MARK: State

    private(set) var facing: CGFloat = 1
    private(set) var isGrounded = false
    private(set) var velocity = CGVector.zero
    private var coyoteTimer: TimeInterval = 0
    private var jumpBufferTimer: TimeInterval = 0
    private var isRisingFromJump = false
    private var airborneSpeed: CGFloat = 0
    private var animTime: TimeInterval = 0
    private var runPhase: CGFloat = 0
    private var squashY: CGFloat = 1
    private var bob: CGFloat = 0

    // MARK: Parts

    private let visual = SKNode()
    private let legFrontNear = SKNode()
    private let legFrontFar = SKNode()
    private let legBackNear = SKNode()
    private let legBackFar = SKNode()
    private let tailPivot = SKNode()
    private let earPivot = SKNode()
    private let head = SKNode()

    static let fur = UIColor(red: 0.86, green: 0.62, blue: 0.36, alpha: 1)
    static let furDark = UIColor(red: 0.62, green: 0.40, blue: 0.22, alpha: 1)
    static let belly = UIColor(red: 0.98, green: 0.89, blue: 0.74, alpha: 1)
    static let outline = UIColor(red: 0.30, green: 0.18, blue: 0.10, alpha: 1)

    override init() {
        super.init()
        name = "dog"
        buildBody()
        setupPhysics()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: Self.bodySize)
        body.allowsRotation = false
        body.affectedByGravity = false   // we apply our own, tunable gravity
        body.friction = 0
        body.restitution = 0
        body.linearDamping = 0
        body.categoryBitMask = PhysicsCategory.dog
        body.collisionBitMask = PhysicsCategory.ground
        body.contactTestBitMask = PhysicsCategory.bone | PhysicsCategory.hazard | PhysicsCategory.finish
        body.usesPreciseCollisionDetection = true
        physicsBody = body
    }

    // MARK: Drawing

    private func shape(_ path: CGPath, fill: UIColor, z: CGFloat, stroke: Bool = true) -> SKShapeNode {
        let node = SKShapeNode(path: path)
        node.fillColor = fill
        node.strokeColor = stroke ? Self.outline : .clear
        node.lineWidth = stroke ? 2.5 : 0
        node.isAntialiased = true
        node.zPosition = z
        return node
    }

    private func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    private func makeLeg(_ pivot: SKNode, at point: CGPoint, color: UIColor, z: CGFloat) {
        pivot.position = point
        pivot.zPosition = z
        pivot.addChild(shape(roundedRect(CGRect(x: -4.5, y: -18, width: 9, height: 20), 4.5), fill: color, z: 0))
        pivot.addChild(shape(CGPath(ellipseIn: CGRect(x: -6, y: -22, width: 13, height: 8), transform: nil), fill: color, z: 0.01))
        visual.addChild(pivot)
    }

    private func buildBody() {
        addChild(visual)

        // Far legs sit behind the body and are a shade darker.
        makeLeg(legFrontFar, at: CGPoint(x: 12, y: -6), color: Self.furDark, z: -2)
        makeLeg(legBackFar, at: CGPoint(x: -24, y: -6), color: Self.furDark, z: -2)

        // Tail
        tailPivot.position = CGPoint(x: -28, y: 6)
        tailPivot.zPosition = -1
        tailPivot.addChild(shape(roundedRect(CGRect(x: -22, y: -3.5, width: 24, height: 7), 3.5), fill: Self.fur, z: 0))
        visual.addChild(tailPivot)

        // Torso and belly
        visual.addChild(shape(roundedRect(CGRect(x: -31, y: -15, width: 62, height: 30), 15), fill: Self.fur, z: 0))
        visual.addChild(shape(CGPath(ellipseIn: CGRect(x: -16, y: -14, width: 34, height: 11), transform: nil), fill: Self.belly, z: 0.1, stroke: false))
        visual.addChild(shape(CGPath(ellipseIn: CGRect(x: -20, y: 2, width: 16, height: 10), transform: nil), fill: Self.furDark, z: 0.1, stroke: false))

        // Near legs in front of the body
        makeLeg(legFrontNear, at: CGPoint(x: 18, y: -6), color: Self.fur, z: 0.5)
        makeLeg(legBackNear, at: CGPoint(x: -18, y: -6), color: Self.fur, z: 0.5)

        // Collar with a little tag
        let collar = shape(roundedRect(CGRect(x: -3, y: -12, width: 7, height: 24), 3), fill: UIColor(red: 0.85, green: 0.15, blue: 0.2, alpha: 1), z: 0.9)
        collar.position = CGPoint(x: 21, y: 8)
        collar.zRotation = -0.35
        visual.addChild(collar)
        let tag = shape(CGPath(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8), transform: nil), fill: UIColor(red: 1, green: 0.82, blue: 0.2, alpha: 1), z: 0.95)
        tag.position = CGPoint(x: 19, y: -4)
        visual.addChild(tag)

        // Head
        head.position = CGPoint(x: 30, y: 16)
        head.zPosition = 1
        visual.addChild(head)
        head.addChild(shape(CGPath(ellipseIn: CGRect(x: -18, y: -17, width: 36, height: 34), transform: nil), fill: Self.fur, z: 0))
        head.addChild(shape(roundedRect(CGRect(x: 6, y: -12, width: 22, height: 15), 7.5), fill: Self.belly, z: 0.1))
        head.addChild(shape(CGPath(ellipseIn: CGRect(x: 20, y: -4, width: 10, height: 8), transform: nil), fill: .black, z: 0.2, stroke: false))
        head.addChild(shape(CGPath(ellipseIn: CGRect(x: 2, y: 1, width: 8, height: 9), transform: nil), fill: .black, z: 0.2, stroke: false))
        head.addChild(shape(CGPath(ellipseIn: CGRect(x: 6, y: 6, width: 3, height: 3), transform: nil), fill: .white, z: 0.3, stroke: false))
        let tongue = shape(roundedRect(CGRect(x: -3, y: -9, width: 7, height: 10), 3.5), fill: UIColor(red: 0.95, green: 0.45, blue: 0.5, alpha: 1), z: 0.05)
        tongue.position = CGPoint(x: 16, y: -10)
        head.addChild(tongue)

        // Floppy ear
        earPivot.position = CGPoint(x: -6, y: 12)
        earPivot.zPosition = 0.4
        earPivot.addChild(shape(CGPath(ellipseIn: CGRect(x: -7, y: -24, width: 14, height: 26), transform: nil), fill: Self.furDark, z: 0))
        head.addChild(earPivot)
    }

    // MARK: Movement

    /// Advances the dog one frame. `groundBelow` comes from the scene's ground probe.
    func step(dt: TimeInterval, input: inout DogInput, groundBelow: Bool) -> DogEvents {
        guard let body = physicsBody else { return DogEvents() }
        let t = CGFloat(dt)
        var events = DogEvents()
        var v = body.velocity

        let wasGrounded = isGrounded
        isGrounded = groundBelow && v.dy <= 60
        if isGrounded {
            coyoteTimer = Self.coyoteTime
            if !wasGrounded {
                events.landed = true
                events.landingSpeed = airborneSpeed
                squashY = max(0.7, 1 - airborneSpeed / 4000)
            }
        } else {
            coyoteTimer -= dt
            airborneSpeed = max(0, -v.dy)
        }

        if input.jumpPressed {
            jumpBufferTimer = Self.jumpBufferTime
            input.jumpPressed = false
        } else {
            jumpBufferTimer -= dt
        }

        // Run left and right with a little acceleration so it feels weighty.
        let target = input.move * Self.runSpeed
        let accel = isGrounded ? Self.groundAccel : Self.airAccel
        v.dx = approach(v.dx, target, accel * t)
        if input.move != 0 { facing = input.move > 0 ? 1 : -1 }

        // Jump
        if jumpBufferTimer > 0 && coyoteTimer > 0 {
            v.dy = Self.jumpVelocity
            jumpBufferTimer = 0
            coyoteTimer = 0
            isGrounded = false
            isRisingFromJump = true
            squashY = 1.25
            events.jumped = true
        }

        // Let go of jump early for a short hop.
        if isRisingFromJump {
            if v.dy <= 0 {
                isRisingFromJump = false
            } else if !input.jumpHeld {
                v.dy *= Self.jumpCutMultiplier
                isRisingFromJump = false
            }
        }

        // Gravity, a bit stronger on the way down for a snappy arc.
        let g = v.dy < 0 ? Self.gravity * Self.fallGravityMultiplier : Self.gravity
        v.dy = max(v.dy - g * t, -Self.maxFallSpeed)

        body.velocity = v
        velocity = v
        animate(dt: dt)
        return events
    }

    func stop() {
        physicsBody?.velocity = .zero
        velocity = .zero
        isRisingFromJump = false
    }

    private func approach(_ value: CGFloat, _ target: CGFloat, _ delta: CGFloat) -> CGFloat {
        value < target ? min(value + delta, target) : max(value - delta, target)
    }

    // MARK: Animation

    private func ease(_ node: SKNode, to angle: CGFloat, rate: CGFloat, dt: CGFloat) {
        node.zRotation += (angle - node.zRotation) * min(1, rate * dt)
    }

    /// Procedural animation: legs swing with speed, ears flop in the air,
    /// the tail never stops wagging.
    func animate(dt: TimeInterval) {
        let t = CGFloat(dt)
        animTime += dt
        let time = CGFloat(animTime)
        let speedFrac = min(abs(velocity.dx) / Self.runSpeed, 1)

        if isGrounded {
            if speedFrac > 0.05 {
                runPhase += t * 18 * max(speedFrac, 0.4)
                let swing = sin(runPhase) * 0.75 * speedFrac
                ease(legFrontNear, to: swing, rate: 30, dt: t)
                ease(legBackFar, to: swing, rate: 30, dt: t)
                ease(legFrontFar, to: -swing, rate: 30, dt: t)
                ease(legBackNear, to: -swing, rate: 30, dt: t)
                bob = abs(cos(runPhase)) * 4 * speedFrac
                ease(earPivot, to: 0.7 + sin(runPhase) * 0.25, rate: 20, dt: t)
                ease(tailPivot, to: 0.5 + sin(time * 12) * 0.2, rate: 20, dt: t)
                ease(head, to: 0.05 * sin(runPhase), rate: 20, dt: t)
            } else {
                for leg in [legFrontNear, legFrontFar, legBackNear, legBackFar] {
                    ease(leg, to: 0, rate: 15, dt: t)
                }
                bob = sin(time * 3) * 1.2
                ease(earPivot, to: 0.3, rate: 10, dt: t)
                ease(tailPivot, to: 0.9 + sin(time * 16) * 0.4, rate: 30, dt: t)
                ease(head, to: 0.08 * sin(time * 1.3), rate: 10, dt: t)
            }
        } else {
            let rising = velocity.dy > 0
            ease(legFrontNear, to: rising ? 0.9 : 0.5, rate: 18, dt: t)
            ease(legFrontFar, to: rising ? 0.7 : 0.4, rate: 18, dt: t)
            ease(legBackNear, to: rising ? -0.9 : -0.3, rate: 18, dt: t)
            ease(legBackFar, to: rising ? -0.7 : -0.2, rate: 18, dt: t)
            ease(earPivot, to: rising ? 1.3 : 2.2 + sin(time * 25) * 0.2, rate: 15, dt: t)
            ease(tailPivot, to: rising ? 0.2 : 1.0, rate: 12, dt: t)
            ease(head, to: rising ? 0.15 : -0.1, rate: 10, dt: t)
            bob += (0 - bob) * min(1, 10 * t)
        }

        // Squash and stretch springs back to normal.
        squashY += (1 - squashY) * min(1, t * 12)
        let squashX = 1 + (1 - squashY) * 0.6
        visual.yScale = squashY
        visual.xScale = facing * squashX
        // Keep the paws planted while squashing.
        visual.position.y = bob - (1 - squashY) * Self.footOffset
    }

    /// A happy hop on the spot (used at the finish).
    func celebrate() {
        facing = 1
        squashY = 1.2
        physicsBody?.velocity = CGVector(dx: 0, dy: Self.jumpVelocity * 0.6)
    }
}
