import QtQuick
import qs.core

// Album art. A new cover slides down over the old one.
// With no art, it's a pattern of squares instead.
Item {
    id: root

    property string source

    clip: true
    onSourceChanged: {
        wipe.stop();
        // Whatever was showing becomes the backdrop
        under.source = over.status === Image.Ready ? over.source : "";
        curtain.height = 0;
        over.source = source;
        if (over.status === Image.Ready)
            wipe.start();
    }
    Component.onCompleted: {
        over.source = source;
        curtain.height = height;
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.pink

        Rectangle {
            anchors.centerIn: parent
            width: 136
            height: 136
            color: Theme.ink

            Rectangle { width: 68; height: 68; x: 68; color: Theme.blue }
            Rectangle { width: 68; height: 68; y: 68; color: Theme.yellow }
            Rectangle { width: 68; height: 68; x: 34; y: 34; color: Theme.violet }
            Rectangle { width: 20; height: 20; x: 58; y: 58; color: Theme.white }
        }
    }

    Image {
        id: under
        anchors.fill: parent
        visible: root.source !== ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 400
        asynchronous: true
    }

    Item {
        id: curtain
        width: parent.width
        clip: true

        Image {
            id: over
            width: root.width
            height: root.height
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 400
            asynchronous: true
            onStatusChanged: if (status === Image.Ready && curtain.height === 0) wipe.start()
        }
    }

    NumberAnimation {
        id: wipe
        target: curtain
        property: "height"
        to: root.height
        duration: Theme.stretchTime
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.outCurve
    }
}
