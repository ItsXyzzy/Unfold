import QtQuick
import qs.core

Text {
    property int weight: 600

    color: Theme.paper
    font.family: Theme.font
    font.pixelSize: 17
    font.weight: weight
    // Qt ignores the weight on bundled variable fonts unless the axis is set too
    font.variableAxes: Theme.variableFont ? ({ wght: weight }) : ({})
    // Equal width digits, so numbers don't wobble as they change
    font.features: ({ tnum: 1 })
    textFormat: Text.PlainText
}
