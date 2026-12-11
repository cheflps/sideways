import SpriteKit
import UIKit

enum PhysicsCategory {
    static let dog: UInt32 = 1 << 0
    static let ground: UInt32 = 1 << 1
    static let bone: UInt32 = 1 << 2
    static let hazard: UInt32 = 1 << 3
    static let finish: UInt32 = 1 << 4
}

final class GameScene: SKScene, SKPhysicsContactDelegate {
    private enum Mode { case playing, won }

    private let level: Level
    private let dog = Dog()
    private let cam = SKCameraNode()
    private let controls = TouchControls()
    private let boneLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var parallax: [Background.Layer] = []

    private var mode = Mode.playing
    private var input = DogInput()
    private var touchRoles: [UITouch: TouchControls.Role] = [:]
    private var keysDown: Set<UIKeyboardHIDUsage> = []
    private var spawnPoint = CGPoint.zero
    private var bonesCollected = 0
    private var totalBones = 0
    private var lastUpdate: TimeInterval = 0
    private var invulnerableTime: TimeInterval = 0
    private var dustTimer: TimeInterval = 0
    private var isBuilt = false

    private let lightTap = UIImpactFeedbackGenerator(style: .light)
    private let thud = UIImpactFeedbackGenerator(style: .medium)
    private let notifier = UINotificationFeedbackGenerator()

    init(size: CGSize, level: Level = .suburbTest) {
        self.level = level
        super.init(size: size)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: Setup

    override func didMove(to view: SKView) {
        guard !isBuilt else { return }
        isBuilt = true

        backgroundColor = Background.sky
        physicsWorld.gravity = .zero          // the dog applies its own gravity
        physicsWorld.contactDelegate = self

        addChild(cam)
        camera = cam
        cam.addChild(controls)
        setupHUD()

        buildLevel()
        buildBackground()

        dog.position = spawnPoint
        dog.zPosition = 10
        addChild(dog)

        layoutForSize()
        snapCamera()
        lightTap.prepare()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard isBuilt else { return }
        layoutForSize()
    }

    private func layoutForSize() {
        controls.layout(for: size)
        boneLabel.position = CGPoint(x: -size.width / 2 + 130, y: size.height / 2 - 60)
    }

    private func setupHUD() {
        boneLabel.fontSize = 34
        boneLabel.fontColor = .white
        boneLabel.horizontalAlignmentMode = .left
        boneLabel.verticalAlignmentMode = .center
        boneLabel.zPosition = 100
        let shadow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        shadow.name = "shadow"
        shadow.fontSize = 34
        shadow.fontColor = UIColor(white: 0, alpha: 0.3)
        shadow.horizontalAlignmentMode = .left
        shadow.verticalAlignmentMode = .center
        shadow.position = CGPoint(x: 2, y: -2)
        shadow.zPosition = -1
        boneLabel.addChild(shadow)
        cam.addChild(boneLabel)
    }

    private func updateHUD() {
        let text = "🦴 \(bonesCollected) / \(totalBones)"
        boneLabel.text = text
        (boneLabel.childNode(withName: "shadow") as? SKLabelNode)?.text = text
    }

    private func buildLevel() {
        let tile = Level.tileSize
        for row in 0..<level.height {
            var col = 0
            while col < level.width {
                let ch = level.tile(col: col, row: row)
                if ch == "#" || ch == "=" {
                    let start = col
                    while col < level.width && level.tile(col: col, row: row) == ch { col += 1 }
                    if ch == "#" {
                        addGroundRun(row: row, cols: start..<col)
                    } else {
                        addLedge(row: row, cols: start..<col)
                    }
                    continue
                }
                let center = level.center(col: col, row: row)
                let floor = center.y - tile / 2
                switch ch {
                case "S": spawnPoint = CGPoint(x: center.x, y: floor + Dog.footOffset + 2)
                case "b": addBone(at: center)
                case "^": addBush(at: CGPoint(x: center.x, y: floor))
                case "D": addDoghouse(at: CGPoint(x: center.x, y: floor))
                default: break
                }
                col += 1
            }
        }

        // Invisible walls at both ends of the level.
        let size = level.pixelSize
        for x in [0, size.width] {
            let wall = SKNode()
            let body = SKPhysicsBody(edgeFrom: CGPoint(x: x, y: -500), to: CGPoint(x: x, y: size.height + 1000))
            body.categoryBitMask = PhysicsCategory.ground
            wall.physicsBody = body
            addChild(wall)
        }
        updateHUD()
    }

    private static let dirt = [UIColor(red: 0.60, green: 0.42, blue: 0.27, alpha: 1),
                               UIColor(red: 0.56, green: 0.39, blue: 0.25, alpha: 1)]
    private static let grass = UIColor(red: 0.38, green: 0.75, blue: 0.30, alpha: 1)
    private static let grassDark = UIColor(red: 0.27, green: 0.58, blue: 0.22, alpha: 1)

    /// One physics body per horizontal run so the dog never snags on tile seams.
    private func addGroundRun(row: Int, cols: Range<Int>) {
        let tile = Level.tileSize
        let first = level.center(col: cols.lowerBound, row: row)
        let width = CGFloat(cols.count) * tile
        let run = SKNode()
        run.position = CGPoint(x: first.x - tile / 2 + width / 2, y: first.y)
        let body = SKPhysicsBody(rectangleOf: CGSize(width: width, height: tile))
        body.isDynamic = false
        body.friction = 0
        body.categoryBitMask = PhysicsCategory.ground
        run.physicsBody = body
        addChild(run)

        for col in cols {
            let center = level.center(col: col, row: row)
            let dirt = SKSpriteNode(color: Self.dirt[(col + row) % 2], size: CGSize(width: tile, height: tile))
            dirt.position = center
            dirt.zPosition = 1
            addChild(dirt)

            if !level.isGround(col: col, row: row - 1) {
                let lip = SKSpriteNode(color: Self.grassDark, size: CGSize(width: tile, height: 20))
                lip.position = CGPoint(x: center.x, y: center.y + tile / 2 - 12)
                lip.zPosition = 2
                addChild(lip)
                let top = SKSpriteNode(color: Self.grass, size: CGSize(width: tile, height: 14))
                top.position = CGPoint(x: center.x, y: center.y + tile / 2 - 7)
                top.zPosition = 3
                addChild(top)
            }
        }
    }

    private func addLedge(row: Int, cols: Range<Int>) {
        let tile = Level.tileSize
        let first = level.center(col: cols.lowerBound, row: row)
        let width = CGFloat(cols.count) * tile
        let height: CGFloat = 22
        let ledge = SKShapeNode(rectOf: CGSize(width: width - 4, height: height), cornerRadius: 8)
        ledge.fillColor = UIColor(red: 0.78, green: 0.55, blue: 0.32, alpha: 1)
        ledge.strokeColor = UIColor(red: 0.40, green: 0.25, blue: 0.14, alpha: 1)
        ledge.lineWidth = 3
        ledge.zPosition = 4
        ledge.position = CGPoint(x: first.x - tile / 2 + width / 2, y: first.y + tile / 2 - height / 2)
        let body = SKPhysicsBody(rectangleOf: CGSize(width: width - 4, height: height))
        body.isDynamic = false
        body.friction = 0
        body.categoryBitMask = PhysicsCategory.ground
        ledge.physicsBody = body
        addChild(ledge)
    }

    private func addBone(at point: CGPoint) {
        let bone = SKNode()
        bone.name = "bone"
        bone.position = point
        bone.zPosition = 6

        let shadow = Self.boneShape(color: UIColor(white: 0, alpha: 0.25))
        shadow.position = CGPoint(x: 3, y: -3)
        bone.addChild(shadow)
        bone.addChild(Self.boneShape(color: UIColor(red: 1, green: 0.97, blue: 0.88, alpha: 1)))
        bone.zRotation = -0.3

        let body = SKPhysicsBody(circleOfRadius: 20)
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.bone
        body.collisionBitMask = 0
        body.contactTestBitMask = PhysicsCategory.dog
        bone.physicsBody = body

        let bobUp = SKAction.moveBy(x: 0, y: 8, duration: 0.6)
        bobUp.timingMode = .easeInEaseOut
        let delay = SKAction.wait(forDuration: Double(point.x.truncatingRemainder(dividingBy: 300)) / 500)
        bone.run(.sequence([delay, .repeatForever(.sequence([bobUp, bobUp.reversed()]))]))
        addChild(bone)
        totalBones += 1
    }

    private static func boneShape(color: UIColor) -> SKNode {
        let node = SKNode()
        let bar = SKShapeNode(rectOf: CGSize(width: 28, height: 9), cornerRadius: 4)
        bar.fillColor = color
        bar.strokeColor = .clear
        node.addChild(bar)
        for (x, y) in [(-14.0, 5.0), (-14.0, -5.0), (14.0, 5.0), (14.0, -5.0)] {
            let knob = SKShapeNode(circleOfRadius: 6.5)
            knob.fillColor = color
            knob.strokeColor = .clear
            knob.position = CGPoint(x: x, y: y)
            node.addChild(knob)
        }
        return node
    }

    private func addBush(at floor: CGPoint) {
        let bush = SKNode()
        bush.name = "bush"
        bush.position = floor
        bush.zPosition = 7
        for (x, y, r) in [(-16.0, 16.0, 17.0), (16.0, 16.0, 17.0), (0.0, 26.0, 20.0)] {
            let puff = SKShapeNode(circleOfRadius: CGFloat(r))
            puff.fillColor = UIColor(red: 0.20, green: 0.48, blue: 0.25, alpha: 1)
            puff.strokeColor = UIColor(red: 0.10, green: 0.30, blue: 0.15, alpha: 1)
            puff.lineWidth = 2.5
            puff.position = CGPoint(x: x, y: y)
            bush.addChild(puff)
        }
        // Thorns
        for i in 0..<9 {
            let angle = CGFloat(i) / 8 * .pi
            let base = CGPoint(x: cos(angle) * 30, y: 18 + sin(angle) * 24)
            let path = CGMutablePath()
            path.move(to: CGPoint(x: base.x - 4, y: base.y))
            path.addLine(to: CGPoint(x: base.x + cos(angle) * 10, y: base.y + sin(angle) * 10))
            path.addLine(to: CGPoint(x: base.x + 4, y: base.y))
            let thorn = SKShapeNode(path: path)
            thorn.fillColor = UIColor(red: 0.85, green: 0.85, blue: 0.70, alpha: 1)
            thorn.strokeColor = .clear
            thorn.zPosition = -0.1
            bush.addChild(thorn)
        }
        let body = SKPhysicsBody(rectangleOf: CGSize(width: 50, height: 36), center: CGPoint(x: 0, y: 18))
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.hazard
        body.collisionBitMask = 0
        body.contactTestBitMask = PhysicsCategory.dog
        bush.physicsBody = body
        addChild(bush)
    }

    private func addDoghouse(at floor: CGPoint) {
        let house = SKNode()
        house.position = floor
        house.zPosition = 5
        let outline = UIColor(red: 0.35, green: 0.12, blue: 0.10, alpha: 1)

        let wall = SKShapeNode(rect: CGRect(x: -55, y: 0, width: 110, height: 80))
        wall.fillColor = UIColor(red: 0.85, green: 0.25, blue: 0.22, alpha: 1)
        wall.strokeColor = outline
        wall.lineWidth = 3
        house.addChild(wall)

        let roofPath = CGMutablePath()
        roofPath.move(to: CGPoint(x: -70, y: 78))
        roofPath.addLine(to: CGPoint(x: 0, y: 135))
        roofPath.addLine(to: CGPoint(x: 70, y: 78))
        roofPath.closeSubpath()
        let roof = SKShapeNode(path: roofPath)
        roof.fillColor = UIColor(red: 0.30, green: 0.30, blue: 0.40, alpha: 1)
        roof.strokeColor = outline
        roof.lineWidth = 3
        house.addChild(roof)

        let doorPath = CGMutablePath()
        doorPath.move(to: CGPoint(x: -24, y: 0))
        doorPath.addLine(to: CGPoint(x: -24, y: 36))
        doorPath.addArc(center: CGPoint(x: 0, y: 36), radius: 24, startAngle: .pi, endAngle: 0, clockwise: true)
        doorPath.addLine(to: CGPoint(x: 24, y: 0))
        doorPath.closeSubpath()
        let door = SKShapeNode(path: doorPath)
        door.fillColor = UIColor(red: 0.18, green: 0.08, blue: 0.06, alpha: 1)
        door.strokeColor = .clear
        house.addChild(door)

        let sign = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        sign.text = "HOME"
        sign.fontSize = 16
        sign.fontColor = .white
        sign.position = CGPoint(x: 0, y: 90)
        house.addChild(sign)

        let body = SKPhysicsBody(rectangleOf: CGSize(width: 60, height: 80), center: CGPoint(x: 0, y: 40))
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.finish
        body.collisionBitMask = 0
        body.contactTestBitMask = PhysicsCategory.dog
        house.physicsBody = body
        addChild(house)
    }

    private func buildBackground() {
        let groundTop = CGFloat(2) * Level.tileSize
        parallax = Background.makeSuburb(groundTop: groundTop,
                                         levelWidth: level.pixelSize.width,
                                         viewWidth: max(size.width, 1400))
        for layer in parallax { addChild(layer.node) }
    }

    // MARK: Game loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdate == 0 ? 1.0 / 60 : min(currentTime - lastUpdate, 1.0 / 30)
        lastUpdate = currentTime

        if mode == .playing {
            input.left = touchRoles.values.contains(.left) || keysDown.contains(.keyboardLeftArrow) || keysDown.contains(.keyboardA)
            input.right = touchRoles.values.contains(.right) || keysDown.contains(.keyboardRightArrow) || keysDown.contains(.keyboardD)
            input.jumpHeld = touchRoles.values.contains(.jump) || !keysDown.isDisjoint(with: Self.jumpKeys)
        } else {
            input = DogInput()
        }

        let events = dog.step(dt: dt, input: &input, groundBelow: isGroundBelowDog())
        handle(events, dt: dt)

        if invulnerableTime > 0 {
            invulnerableTime -= dt
            dog.alpha = invulnerableTime > 0 ? (Int(invulnerableTime * 12) % 2 == 0 ? 0.35 : 1) : 1
        }
        if dog.position.y < -150 && mode == .playing {
            respawn()
        }

        updateCamera(dt: dt)
    }

    /// Checks a thin strip just under the paws for ground or a ledge.
    /// (A box query is more reliable than SpriteKit ray casts, which can miss
    /// a surface the dog is resting exactly on.)
    private func isGroundBelowDog() -> Bool {
        let footY = dog.position.y - Dog.footOffset
        let inset: CGFloat = 6   // stay clear of walls beside the dog
        let probe = CGRect(x: dog.position.x - Dog.bodySize.width / 2 + inset,
                           y: footY - 6,
                           width: Dog.bodySize.width - inset * 2,
                           height: 8)
        var hit = false
        physicsWorld.enumerateBodies(in: probe) { body, stop in
            if body.categoryBitMask & PhysicsCategory.ground != 0 {
                hit = true
                stop.pointee = true
            }
        }
        return hit
    }

    private func handle(_ events: DogEvents, dt: TimeInterval) {
        let feet = CGPoint(x: dog.position.x, y: dog.position.y - Dog.footOffset)
        if events.jumped {
            spawnDust(at: feet, count: 5, power: 60)
            lightTap.impactOccurred(intensity: 0.5)
        }
        if events.landed && events.landingSpeed > 250 {
            spawnDust(at: feet, count: Int(min(10, events.landingSpeed / 120)), power: events.landingSpeed / 8)
            thud.impactOccurred(intensity: min(1, events.landingSpeed / 1400))
        }
        // Little puffs while running fast.
        if dog.isGrounded && abs(dog.velocity.dx) > Dog.runSpeed * 0.8 {
            dustTimer -= dt
            if dustTimer <= 0 {
                dustTimer = 0.14
                spawnDust(at: CGPoint(x: feet.x - dog.facing * 20, y: feet.y), count: 1, power: 30)
            }
        }
    }

    private func updateCamera(dt: TimeInterval, snap: Bool = false) {
        let halfW = size.width / 2
        let halfH = size.height / 2
        let levelSize = level.pixelSize
        let lookAhead = dog.facing * 120 + dog.velocity.dx * 0.15
        var target = CGPoint(x: dog.position.x + lookAhead, y: dog.position.y + 80)
        target.x = min(max(target.x, halfW), max(halfW, levelSize.width - halfW))
        target.y = min(max(target.y, halfH), max(halfH, levelSize.height - halfH))

        if snap {
            cam.position = target
        } else {
            let k = min(1, CGFloat(dt) * 5)
            cam.position.x += (target.x - cam.position.x) * k
            cam.position.y += (target.y - cam.position.y) * k
        }

        let viewLeft = cam.position.x - halfW
        let viewBottom = cam.position.y - halfH
        for layer in parallax {
            layer.node.position = CGPoint(x: viewLeft * layer.factor, y: viewBottom * layer.factor)
        }
    }

    private func snapCamera() {
        updateCamera(dt: 0, snap: true)
    }

    // MARK: Contacts

    func didBegin(_ contact: SKPhysicsContact) {
        let other = contact.bodyA.categoryBitMask == PhysicsCategory.dog ? contact.bodyB : contact.bodyA
        guard let node = other.node else { return }
        switch other.categoryBitMask {
        case PhysicsCategory.bone: collect(node)
        case PhysicsCategory.hazard: ouch(from: node)
        case PhysicsCategory.finish: win()
        default: break
        }
    }

    private func collect(_ bone: SKNode) {
        guard bone.physicsBody != nil, mode == .playing else { return }
        bone.physicsBody = nil
        bonesCollected += 1
        updateHUD()
        lightTap.impactOccurred()
        sparkle(at: bone.position)
        bone.removeAllActions()
        bone.run(.sequence([
            .group([.scale(to: 1.8, duration: 0.25), .fadeOut(withDuration: 0.25), .moveBy(x: 0, y: 40, duration: 0.25)]),
            .removeFromParent(),
        ]))
        boneLabel.run(.sequence([.scale(to: 1.25, duration: 0.08), .scale(to: 1, duration: 0.12)]))
    }

    private func ouch(from hazard: SKNode) {
        guard invulnerableTime <= 0, mode == .playing else { return }
        invulnerableTime = 1.2
        notifier.notificationOccurred(.warning)
        let away: CGFloat = dog.position.x < hazard.position.x ? -1 : 1
        dog.physicsBody?.velocity = CGVector(dx: away * 420, dy: 700)
        spawnStars(at: CGPoint(x: dog.position.x, y: dog.position.y + 40))
    }

    private func respawn() {
        dog.stop()
        dog.position = spawnPoint
        invulnerableTime = 1.0
        snapCamera()
    }

    private func win() {
        guard mode == .playing else { return }
        mode = .won
        notifier.notificationOccurred(.success)
        dog.celebrate()

        let panel = SKShapeNode(rectOf: CGSize(width: 460, height: 220), cornerRadius: 28)
        panel.fillColor = UIColor(white: 1, alpha: 0.92)
        panel.strokeColor = UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1)
        panel.lineWidth = 6
        panel.zPosition = 200
        panel.setScale(0.1)

        let title = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        title.text = "Good dog! 🐶"
        title.fontSize = 52
        title.fontColor = UIColor(red: 0.85, green: 0.35, blue: 0.15, alpha: 1)
        title.position = CGPoint(x: 0, y: 30)
        panel.addChild(title)

        let score = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        score.text = "Bones found: \(bonesCollected) of \(totalBones)"
        score.fontSize = 28
        score.fontColor = .darkGray
        score.position = CGPoint(x: 0, y: -22)
        panel.addChild(score)

        let hint = SKLabelNode(fontNamed: "AvenirNext-Medium")
        hint.text = "Tap to play again"
        hint.fontSize = 22
        hint.fontColor = .gray
        hint.position = CGPoint(x: 0, y: -72)
        panel.addChild(hint)

        cam.addChild(panel)
        let pop = SKAction.scale(to: 1, duration: 0.35)
        pop.timingMode = .easeOut
        panel.run(pop)
        for i in 0..<6 {
            run(.sequence([.wait(forDuration: Double(i) * 0.15), .run { [weak self] in
                guard let self else { return }
                self.sparkle(at: CGPoint(x: self.dog.position.x + CGFloat.random(in: -80...80),
                                         y: self.dog.position.y + CGFloat.random(in: 20...120)))
            }]))
        }
    }

    private func restart() {
        let fresh = GameScene(size: size, level: level)
        fresh.scaleMode = scaleMode
        view?.presentScene(fresh, transition: .fade(withDuration: 0.5))
    }

    // MARK: Effects

    private func spawnDust(at point: CGPoint, count: Int, power: CGFloat) {
        for _ in 0..<max(count, 1) {
            let puff = SKShapeNode(circleOfRadius: CGFloat.random(in: 4...8))
            puff.fillColor = UIColor(red: 0.90, green: 0.85, blue: 0.75, alpha: 0.85)
            puff.strokeColor = .clear
            puff.position = point
            puff.zPosition = 11
            addChild(puff)
            let dx = CGFloat.random(in: -1...1) * power
            let dy = CGFloat.random(in: 0.2...0.6) * power
            let drift = SKAction.moveBy(x: dx, y: dy, duration: 0.4)
            drift.timingMode = .easeOut
            puff.run(.sequence([.group([drift, .scale(to: 1.8, duration: 0.4), .fadeOut(withDuration: 0.4)]), .removeFromParent()]))
        }
    }

    private func sparkle(at point: CGPoint) {
        for i in 0..<8 {
            let star = SKShapeNode(circleOfRadius: 4)
            star.fillColor = UIColor(red: 1, green: 0.9, blue: 0.4, alpha: 1)
            star.strokeColor = .clear
            star.position = point
            star.zPosition = 12
            addChild(star)
            let angle = CGFloat(i) / 8 * 2 * .pi
            let move = SKAction.moveBy(x: cos(angle) * 50, y: sin(angle) * 50, duration: 0.35)
            move.timingMode = .easeOut
            star.run(.sequence([.group([move, .fadeOut(withDuration: 0.35), .scale(to: 0.3, duration: 0.35)]), .removeFromParent()]))
        }
    }

    private func spawnStars(at point: CGPoint) {
        for i in 0..<5 {
            let star = SKLabelNode(text: "✦")
            star.fontSize = 26
            star.fontColor = .yellow
            star.position = point
            star.zPosition = 12
            addChild(star)
            let angle = CGFloat(i) / 5 * 2 * .pi
            star.run(.sequence([
                .group([.moveBy(x: cos(angle) * 40, y: sin(angle) * 30 + 20, duration: 0.5), .fadeOut(withDuration: 0.5)]),
                .removeFromParent(),
            ]))
        }
    }

    // MARK: Touch input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if mode == .won {
            restart()
            return
        }
        for touch in touches {
            let role = controls.role(at: touch.location(in: cam))
            touchRoles[touch] = role
            if role == .jump { input.jumpPressed = true }
        }
        refreshButtons()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let role = touchRoles[touch], role != .jump else { continue }
            touchRoles[touch] = controls.steeringRole(at: touch.location(in: cam))
        }
        refreshButtons()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { touchRoles[touch] = nil }
        refreshButtons()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }

    private func refreshButtons() {
        controls.show(pressed: Set(touchRoles.values))
    }

    // MARK: Keyboard input

    private static let jumpKeys: Set<UIKeyboardHIDUsage> = [.keyboardSpacebar, .keyboardUpArrow, .keyboardW]
    private static let handledKeys: Set<UIKeyboardHIDUsage> = jumpKeys.union([.keyboardLeftArrow, .keyboardRightArrow, .keyboardA, .keyboardD])

    /// Returns true if the key belongs to the game.
    func handleKey(_ key: UIKeyboardHIDUsage, down: Bool) -> Bool {
        guard Self.handledKeys.contains(key) else { return false }
        if down {
            if mode == .won {
                if Self.jumpKeys.contains(key) { restart() }
                return true
            }
            if Self.jumpKeys.contains(key) && keysDown.isDisjoint(with: Self.jumpKeys) {
                input.jumpPressed = true
            }
            keysDown.insert(key)
        } else {
            keysDown.remove(key)
        }
        return true
    }
}
