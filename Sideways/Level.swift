import CoreGraphics

/// A level drawn as text, one string per row (top row first).
///
///   .  empty sky
///   #  ground (solid dirt with grass on top)
///   =  floating ledge
///   b  bone to collect
///   ^  thorny bush (ouch!)
///   S  where the dog starts
///   D  the doghouse (finish)
struct Level {
    static let tileSize: CGFloat = 64

    let name: String
    let rows: [[Character]]
    let width: Int
    let height: Int

    init(name: String, layout: [String]) {
        self.name = name
        let w = layout.map(\.count).max() ?? 0
        rows = layout.map { line in
            Array(line) + Array(repeating: ".", count: w - line.count)
        }
        width = w
        height = layout.count
    }

    func tile(col: Int, row: Int) -> Character {
        guard row >= 0, row < height, col >= 0, col < width else { return "." }
        return rows[row][col]
    }

    func isGround(col: Int, row: Int) -> Bool {
        tile(col: col, row: row) == "#"
    }

    /// Centre of a tile in scene coordinates (y grows upward in SpriteKit).
    func center(col: Int, row: Int) -> CGPoint {
        CGPoint(x: (CGFloat(col) + 0.5) * Self.tileSize,
                y: (CGFloat(height - row) - 0.5) * Self.tileSize)
    }

    var pixelSize: CGSize {
        CGSize(width: CGFloat(width) * Self.tileSize, height: CGFloat(height) * Self.tileSize)
    }
}

extension Level {
    /// Prototype level: a quick stroll through the suburbs.
    static let suburbTest = Level(name: "Suburb", layout: [
        "................................................................................................",
        "................................................................................................",
        "................................................................................................",
        "................................................................................................",
        "............................bb.................bb......................bbb......................",
        "...............b...........====...........................bb...........===......................",
        "...............................................==........####...................................",
        "..S...bbb.....####...............^.....................######.......^^.......bb............D....",
        "######################...############..######......##########...#################..#############",
        "######################...############..######......##########...#################..#############",
    ])
}
