import QtQuick
import QtQuick.Effects
import qs

// Draw the rounded silhouette without rendering the card contents to a texture.
RectangularShadow {
  required property Rectangle targetCard
  anchors.fill: targetCard
  z: targetCard.z
  opacity: targetCard.opacity
  radius: targetCard.radius
  offset: Qt.vector2d(0, 4)
  blur: 18
  color: Glass.shadow
}
