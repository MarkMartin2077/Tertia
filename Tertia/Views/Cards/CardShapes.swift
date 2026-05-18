//
//  CardShapes.swift
//  Tertia
//
//  Created by Mark Martin on 5/18/26.
//

import SwiftUI

/// Custom branded primitives replacing SF Symbols. All three shapes are
/// designed to render at the same visual weight when stroked or filled —
/// the SF Symbol family has inconsistent stroke/fill density across glyphs
/// (outlined circle reads dainty, filled triangle reads heavy).
///
/// Each shape applies an optical inset to its bounding rect so the rendered
/// glyphs have matching visual weight. A naked `Rectangle` fills 100% of its
/// bounds; an equilateral triangle only fills ~50%. Without compensation,
/// squares look heavy and crowd each other in count=3 layouts. Insets tuned
/// so 1/2/3 of any shape read at the same density.

struct TertiaCircle: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = min(rect.width, rect.height) * 0.06
        return Path(ellipseIn: rect.insetBy(dx: inset, dy: inset))
    }
}

struct TertiaSquare: Shape {
    /// 1pt corner radius softens the corners just enough to feel
    /// "considered" without losing the squareness. Larger inset than
    /// circle/triangle to balance optical weight — a filled square at
    /// 100% of bounds reads ~2x heavier than a triangle.
    func path(in rect: CGRect) -> Path {
        let inset = min(rect.width, rect.height) * 0.16
        let innerRect = rect.insetBy(dx: inset, dy: inset)
        return Path(roundedRect: innerRect, cornerRadius: 1)
    }
}

struct TertiaTriangle: Shape {
    /// Equilateral pointing up. Vertex rounding caused visible artifacts at
    /// small sizes during prototyping, so v1 keeps sharp corners. If
    /// designer feedback wants soft vertices we can switch to a stroke with
    /// `lineJoin: .round` rather than baking it into the path.
    /// No inset — the triangle's own geometry only fills ~50% of its
    /// bounding rect, which is the baseline the others compensate toward.
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
