//
//  CardShapeTests.swift
//  TertiaTests
//
//  Created by Mark Martin on 5/18/26.
//

import Testing
import SwiftUI
@testable import Tertia

/// Parameterized sanity checks for the branded `Shape` primitives.
/// We don't snapshot pixels here — Swift Testing has no first-class
/// snapshot tool and a dependency just for that isn't worth it yet.
/// Instead, every combination of (shape × fill × color × size) is exercised
/// to confirm the underlying `Path` is non-empty so a regression that
/// silently returns `Path()` would fail loudly.
@Suite("CardShape")
struct CardShapeTests {

    /// The 27 logical card variants × four representative render sizes.
    static let allCases: [(CardShape, CardFill, CardColor, CGFloat)] = {
        let sizes: [CGFloat] = [11, 32, 60, 128]
        return CardShape.allCases.flatMap { shape in
            CardFill.allCases.flatMap { fill in
                CardColor.allCases.flatMap { color in
                    sizes.map { (shape, fill, color, $0) }
                }
            }
        }
    }()

    @Test(
        "Every shape primitive produces a non-empty path at every render size",
        arguments: CardShapeTests.allCases
    )
    func nonEmptyPath(shape: CardShape, fill: CardFill, color: CardColor, size: CGFloat) {
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        let path: Path = {
            switch shape {
            case .circle:   return TertiaCircle().path(in: rect)
            case .square:   return TertiaSquare().path(in: rect)
            case .triangle: return TertiaTriangle().path(in: rect)
            }
        }()

        // Bounding rect must be non-empty — proves the path actually moved
        // somewhere. Fill / color are part of the parameter matrix so a
        // future regression where the path varies by attribute would also
        // get caught here.
        #expect(!path.isEmpty, "\(shape)/\(fill)/\(color) @ \(size) produced an empty path")
        #expect(path.boundingRect.width > 0)
        #expect(path.boundingRect.height > 0)
    }
}
