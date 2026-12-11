import SpriteKit

/// On-screen buttons that ride along with the camera.
/// Left side of the screen steers, right side jumps, so thumbs never have to be precise.
final class TouchControls: SKNode {
    enum Role { case left, right, jump }

    private let leftButton = TouchControls.makeButton(radius: 52, glyph: "◀︎")
    private let rightButton = TouchControls.makeButton(radius: 52, glyph: "▶︎")
    private let jumpButton = TouchControls.makeButton(radius: 66, glyph: "⤒")
    private var sceneSize = CGSize.zero

    override init() {
        super.init()
        zPosition = 100
        addChild(leftButton)
        addChild(rightButton)
        addChild(jumpButton)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private static func makeButton(radius: CGFloat, glyph: String) -> SKShapeNode {
        let button = SKShapeNode(circleOfRadius: radius)
        button.fillColor = UIColor(white: 1, alpha: 0.22)
        button.strokeColor = UIColor(white: 1, alpha: 0.6)
        button.lineWidth = 3
        let label = SKLabelNode(text: glyph)
        label.fontName = "AvenirNext-Heavy"
        label.fontSize = radius * 0.9
        label.fontColor = UIColor(white: 1, alpha: 0.9)
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.zPosition = 1
        button.addChild(label)
        return button
    }

    /// Positions buttons for the current scene size (coordinates are relative to the camera).
    func layout(for size: CGSize) {
        sceneSize = size
        let halfW = size.width / 2
        let halfH = size.height / 2
        leftButton.position = CGPoint(x: -halfW + 150, y: -halfH + 95)
        rightButton.position = CGPoint(x: -halfW + 280, y: -halfH + 95)
        jumpButton.position = CGPoint(x: halfW - 160, y: -halfH + 105)
    }

    /// Which control a touch at `point` (in camera space) belongs to.
    func role(at point: CGPoint) -> Role {
        if point.x >= 0 { return .jump }
        return steeringRole(at: point)
    }

    /// Left half of the screen acts like a rocker: slide your thumb to change direction.
    func steeringRole(at point: CGPoint) -> Role {
        let split = (leftButton.position.x + rightButton.position.x) / 2
        return point.x < split ? .left : .right
    }

    func show(pressed roles: Set<Role>) {
        highlight(leftButton, roles.contains(.left))
        highlight(rightButton, roles.contains(.right))
        highlight(jumpButton, roles.contains(.jump))
    }

    private func highlight(_ button: SKShapeNode, _ on: Bool) {
        button.fillColor = UIColor(white: 1, alpha: on ? 0.5 : 0.22)
        button.setScale(on ? 0.92 : 1)
    }
}
