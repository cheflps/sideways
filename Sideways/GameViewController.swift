import UIKit
import SpriteKit

final class GameViewController: UIViewController {
    /// The game world is always this many points tall; the width follows the
    /// device's aspect ratio, so iPhone shows a wider view than iPad.
    static let sceneHeight: CGFloat = 640

    private var skView: SKView { view as! SKView }

    override func loadView() {
        view = SKView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        skView.isMultipleTouchEnabled = true
        skView.ignoresSiblingOrder = true
        // Set these to true to see frame rate and node count while tuning.
        skView.showsFPS = false
        skView.showsNodeCount = false
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let bounds = skView.bounds
        guard bounds.width > 0, bounds.height > 0 else { return }
        let size = CGSize(width: Self.sceneHeight * bounds.width / bounds.height, height: Self.sceneHeight)
        if let scene = skView.scene {
            if scene.size != size { scene.size = size }
        } else {
            let scene = GameScene(size: size)
            scene.scaleMode = .aspectFill
            skView.presentScene(scene)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
    }

    override var canBecomeFirstResponder: Bool { true }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    // MARK: Hardware keyboard (arrow keys / WASD / space), handy in the Simulator

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !forward(presses, down: true) { super.pressesBegan(presses, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !forward(presses, down: false) { super.pressesEnded(presses, with: event) }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !forward(presses, down: false) { super.pressesCancelled(presses, with: event) }
    }

    private func forward(_ presses: Set<UIPress>, down: Bool) -> Bool {
        guard let scene = skView.scene as? GameScene else { return false }
        var handled = false
        for press in presses {
            if let key = press.key, scene.handleKey(key.keyCode, down: down) {
                handled = true
            }
        }
        return handled
    }
}
