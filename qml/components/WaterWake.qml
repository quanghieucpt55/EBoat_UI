pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Foam trail astern of the transom. Length and opacity follow the speed.

    This item has no size of its own: its origin is the point the trail starts
    from, and the fan is rotated onto the screen direction the hull is running
    away towards. That keeps the trail consistent with the fixed perspective of
    the vessel render.

    Built from rotated rectangles with an alpha gradient, so there is no blur,
    no shader and no per-frame repaint: the whole effect is a handful of
    textured quads the GPU transforms for free.
*/
Item {
    id: root

    // 0 at standstill, 1 at top speed.
    property real speedRatio: 0
    property color tint: Theme.accent
    // Screen direction the trail runs towards, Canvas convention: 0 is right,
    // 90 is down.
    property real directionDeg: 180
    property real maxLength: 120
    property real trailWidth: 40

    property real shownRatio: Math.max(0, Math.min(1, speedRatio))

    Behavior on shownRatio {
        NumberAnimation {
            duration: Theme.animSlow
            easing.type: Easing.OutCubic
        }
    }

    component Streak: Rectangle {
        property real spread: 0
        property real lengthFactor: 1.0

        height: root.maxLength * root.shownRatio * lengthFactor
        // Every streak pivots about the same point, the top centre of the fan.
        x: (parent.width - width) / 2
        y: 0
        transformOrigin: Item.Top
        rotation: spread
        opacity: Math.min(1, root.shownRatio * 2.4)
        // No radius on purpose: radius together with a gradient on a rectangle
        // that shrinks to nothing trips an assertion in the scene graph
        // rectangle node.
        visible: height > 1.0

        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(root.tint, 0.42) }
            GradientStop { position: 0.45; color: Theme.alpha(root.tint, 0.16) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // The fan points straight down in its own frame, then the whole group is
    // turned onto the astern direction about its top centre.
    Item {
        width: root.trailWidth
        height: root.maxLength
        x: -width / 2
        y: 0
        transformOrigin: Item.Top
        rotation: root.directionDeg - 90

        Streak {
            width: root.trailWidth * 0.30
            spread: -15
            lengthFactor: 0.86
        }

        Streak {
            width: root.trailWidth * 0.44
            spread: 0
            lengthFactor: 1.0
        }

        Streak {
            width: root.trailWidth * 0.30
            spread: 15
            lengthFactor: 0.86
        }
    }
}
