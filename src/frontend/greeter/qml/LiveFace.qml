/*
    SPDX-FileCopyrightText: 2026 Øystein Krog

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick

// A live picture over the user picture. It draws nothing until the shader and tex0.png are ready,
// so the normal picture below it is always the fallback. The effect holds data only, no program code.
Item {
    id: root

    // Name of a folder in /usr/share/live-face with face.frag.qsb and tex0.png to tex3.png. Empty turns it off.
    // Only a plain name is allowed, so the setting cannot point to files outside that root-owned folder.
    property string effectName
    property string effectUrl: /^[a-z0-9-]+$/.test(effectName) ? "file:///usr/share/live-face/" + effectName + "/" : ""
    // Width of the circle.
    property real faceSize
    property real canvas: 2
    property real loopTime: 60
    property int fps: 30

    readonly property bool ready: effectUrl !== "" && GraphicsInfo.api !== GraphicsInfo.Software
        && img0.status === Image.Ready && effect.status !== ShaderEffect.Error && effect.fragmentShader != ""
    property real time: 0
    readonly property bool shown: visible && Window.visibility !== Window.Hidden

    width: faceSize * canvas
    height: width
    opacity: ready ? 1 : 0
    visible: opacity > 0
    enabled: false // never takes a click or a key from the login form

    Behavior on opacity {
        NumberAnimation { duration: 400 }
    }

    component Tex: Image {
        visible: false
        asynchronous: true
        mipmap: true
        smooth: true
    }
    Tex { id: img0; source: root.effectUrl === "" ? "" : root.effectUrl + "tex0.png" }
    Tex { id: img1; source: root.effectUrl === "" ? "" : root.effectUrl + "tex1.png" }
    Tex { id: img2; source: root.effectUrl === "" ? "" : root.effectUrl + "tex2.png" }
    Tex { id: img3; source: root.effectUrl === "" ? "" : root.effectUrl + "tex3.png" }

    Timer {
        readonly property double start: Date.now()
        interval: 1000 / root.fps
        repeat: true
        running: root.ready && root.shown
        onTriggered: root.time = ((Date.now() - start) / 1000) % root.loopTime
    }

    ShaderEffect {
        id: effect
        anchors.fill: parent
        blending: true

        property real time: root.time
        property real loopTime: root.loopTime
        property real canvas: root.canvas
        property Image tex0: img0
        property Image tex1: img1.status === Image.Ready ? img1 : img0
        property Image tex2: img2.status === Image.Ready ? img2 : img0
        property Image tex3: img3.status === Image.Ready ? img3 : img0

        fragmentShader: root.effectUrl === "" ? "" : root.effectUrl + "face.frag.qsb"
    }
}
