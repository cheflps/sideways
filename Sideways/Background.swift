import SpriteKit

/// Layered suburb scenery that scrolls slower than the ground for depth.
enum Background {
    struct Layer {
        let node: SKNode
        /// 0 = moves with the ground, 1 = stuck to the sky.
        let factor: CGFloat
    }

    static let sky = UIColor(red: 0.55, green: 0.80, blue: 0.98, alpha: 1)

    /// Builds the layers. `groundTop` is where the grass sits, `span` how wide the level is.
    static func makeSuburb(groundTop: CGFloat, levelWidth: CGFloat, viewWidth: CGFloat) -> [Layer] {
        var rng = SeededRandom(seed: 7)
        var layers: [Layer] = []

        // Clouds drift almost with the sky.
        let clouds = SKNode()
        clouds.zPosition = -90
        let cloudFactor: CGFloat = 0.9
        var x: CGFloat = 0
        while x < levelWidth * (1 - cloudFactor) + viewWidth + 400 {
            let cloud = makeCloud(scale: rng.next(in: 0.7...1.3))
            cloud.position = CGPoint(x: x, y: rng.next(in: 430...590))
            clouds.addChild(cloud)
            x += rng.next(in: 280...520)
        }
        layers.append(Layer(node: clouds, factor: cloudFactor))

        // Distant hills.
        let hills = SKNode()
        hills.zPosition = -80
        let hillFactor: CGFloat = 0.75
        x = -200
        while x < levelWidth * (1 - hillFactor) + viewWidth + 400 {
            let r = rng.next(in: 180...300)
            let hill = SKShapeNode(ellipseOf: CGSize(width: r * 2.4, height: r * 1.4))
            hill.fillColor = UIColor(red: 0.55, green: 0.78, blue: 0.55, alpha: 1)
            hill.strokeColor = .clear
            hill.position = CGPoint(x: x, y: groundTop + 20)
            hills.addChild(hill)
            x += r * 1.6
        }
        layers.append(Layer(node: hills, factor: hillFactor))

        // Houses and trees along the street.
        let street = SKNode()
        street.zPosition = -70
        let streetFactor: CGFloat = 0.5
        x = 40
        let palette: [UIColor] = [
            UIColor(red: 0.98, green: 0.85, blue: 0.62, alpha: 1),
            UIColor(red: 0.80, green: 0.88, blue: 0.98, alpha: 1),
            UIColor(red: 0.98, green: 0.78, blue: 0.78, alpha: 1),
            UIColor(red: 0.85, green: 0.95, blue: 0.80, alpha: 1),
            UIColor(red: 0.95, green: 0.95, blue: 0.88, alpha: 1),
        ]
        while x < levelWidth * (1 - streetFactor) + viewWidth + 400 {
            if rng.next(in: 0...1) < 0.7 {
                let w = rng.next(in: 170...240)
                let house = makeHouse(width: w, height: rng.next(in: 110...160), color: palette[rng.index(palette.count)])
                house.position = CGPoint(x: x + w / 2, y: groundTop - 6)
                street.addChild(house)
                x += w + rng.next(in: 30...90)
            } else {
                let tree = makeTree(height: rng.next(in: 120...190))
                tree.position = CGPoint(x: x + 50, y: groundTop - 6)
                street.addChild(tree)
                x += 110
            }
        }
        // Lawn behind the street so gaps in the ground look like ditches, not sky.
        let lawnWidth = levelWidth * (1 - streetFactor) + viewWidth + 800
        let lawn = SKSpriteNode(color: UIColor(red: 0.42, green: 0.62, blue: 0.36, alpha: 1),
                                size: CGSize(width: lawnWidth, height: groundTop + 400))
        lawn.anchorPoint = CGPoint(x: 0, y: 1)
        lawn.position = CGPoint(x: -400, y: groundTop - 6)
        lawn.zPosition = -1
        street.addChild(lawn)
        layers.append(Layer(node: street, factor: streetFactor))
        return layers
    }

    private static func makeCloud(scale: CGFloat) -> SKNode {
        let cloud = SKNode()
        for (dx, dy, r) in [(-40.0, 0.0, 28.0), (0.0, 12.0, 38.0), (42.0, 0.0, 30.0), (10.0, -8.0, 30.0)] {
            let puff = SKShapeNode(circleOfRadius: CGFloat(r))
            puff.fillColor = UIColor(white: 1, alpha: 0.95)
            puff.strokeColor = .clear
            puff.position = CGPoint(x: CGFloat(dx), y: CGFloat(dy))
            cloud.addChild(puff)
        }
        cloud.setScale(scale)
        return cloud
    }

    private static func makeHouse(width w: CGFloat, height h: CGFloat, color: UIColor) -> SKNode {
        let house = SKNode()
        let outline = UIColor(red: 0.35, green: 0.35, blue: 0.45, alpha: 0.6)

        let wall = SKShapeNode(rect: CGRect(x: -w / 2, y: 0, width: w, height: h))
        wall.fillColor = color
        wall.strokeColor = outline
        wall.lineWidth = 2
        house.addChild(wall)

        let roofPath = CGMutablePath()
        roofPath.move(to: CGPoint(x: -w / 2 - 16, y: h))
        roofPath.addLine(to: CGPoint(x: 0, y: h + w * 0.38))
        roofPath.addLine(to: CGPoint(x: w / 2 + 16, y: h))
        roofPath.closeSubpath()
        let roof = SKShapeNode(path: roofPath)
        roof.fillColor = UIColor(red: 0.55, green: 0.30, blue: 0.28, alpha: 1)
        roof.strokeColor = outline
        roof.lineWidth = 2
        house.addChild(roof)

        let door = SKShapeNode(rect: CGRect(x: -14, y: 0, width: 28, height: 50), cornerRadius: 4)
        door.fillColor = UIColor(red: 0.45, green: 0.30, blue: 0.22, alpha: 1)
        door.strokeColor = .clear
        house.addChild(door)

        for wx in [-w / 2 + 30, w / 2 - 30] {
            let window = SKShapeNode(rect: CGRect(x: wx - 16, y: h - 56, width: 32, height: 30), cornerRadius: 3)
            window.fillColor = UIColor(red: 0.75, green: 0.90, blue: 1.0, alpha: 1)
            window.strokeColor = outline
            window.lineWidth = 2
            house.addChild(window)
        }
        return house
    }

    private static func makeTree(height h: CGFloat) -> SKNode {
        let tree = SKNode()
        let trunk = SKShapeNode(rect: CGRect(x: -9, y: 0, width: 18, height: h * 0.55), cornerRadius: 4)
        trunk.fillColor = UIColor(red: 0.50, green: 0.34, blue: 0.22, alpha: 1)
        trunk.strokeColor = .clear
        tree.addChild(trunk)
        for (dx, dy, r) in [(0.0, 0.75, 0.30), (-0.22, 0.6, 0.22), (0.22, 0.6, 0.22)] {
            let leaves = SKShapeNode(circleOfRadius: h * CGFloat(r))
            leaves.fillColor = UIColor(red: 0.35, green: 0.65, blue: 0.35, alpha: 1)
            leaves.strokeColor = .clear
            leaves.position = CGPoint(x: h * CGFloat(dx), y: h * CGFloat(dy))
            tree.addChild(leaves)
        }
        return tree
    }
}

/// Small deterministic random generator so the scenery looks the same every run.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }

    mutating func nextUInt() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func next(in range: ClosedRange<CGFloat>) -> CGFloat {
        let unit = CGFloat(nextUInt() % 10_000) / 10_000
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    mutating func index(_ count: Int) -> Int {
        Int(nextUInt() % UInt64(count))
    }
}
