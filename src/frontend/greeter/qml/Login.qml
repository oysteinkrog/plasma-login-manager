/*
 * SPDX-FileCopyrightText: Oliver Beard
 * SPDX-FileCopyrightText: David Edmundson
 *
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import org.kde.breeze.components

import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15 as QQC2

import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.plasma.extras 2.0 as PlasmaExtras
import org.kde.kirigami 2.20 as Kirigami

import org.kde.plasma.login as PlasmaLogin

SessionManagementScreen {
    id: root
    property Item mainPasswordBox: passwordBox

    property bool showUsernamePrompt: !showUserList

    property bool loginScreenUiVisible: false

    //the y position that should be ensured visible when the on screen keyboard is visible
    property int visibleBoundary: mapFromItem(loginButton, 0, 0).y
    onHeightChanged: visibleBoundary = mapFromItem(loginButton, 0, 0).y + loginButton.height + Kirigami.Units.smallSpacing

    property real fontSize: Kirigami.Theme.defaultFont.pointSize

    // The user picture is 7 grid units wide by default. A bigger one grows upward from the prompt.
    readonly property real faceSize: Kirigami.Units.gridUnit * Math.max(7, PlasmaLogin.Settings.faceSize)
    readonly property list<Binding> faceSizeBindings: [
        Binding {
            target: root.userList.currentItem
            property: "faceSize"
            value: root.faceSize
            when: root.userList.currentItem !== null
        },
        Binding {
            target: root.userList
            property: "implicitHeight"
            value: root.userList.userItemHeight + root.faceSize - Kirigami.Units.gridUnit * 7
        }
    ]

    // A big user picture needs room for the clock above it, so the picture and the prompt move down, but never so
    // far that the buttons below leave the screen. This is the distance; the main stack grows by twice as much.
    function faceShift(screenHeight: real): real {
        const u = Kirigami.Units.gridUnit;
        return Math.max(0, Math.min(faceSize + u * 13.5 - screenHeight / 2, screenHeight / 2 - u * 20));
    }

    // A live shader picture over the user picture. Off without a setting; the normal picture is the fallback.
    readonly property LiveFace liveFace: LiveFace {
        parent: root.userList.currentItem
        anchors.horizontalCenter: parent?.horizontalCenter
        y: (faceSize - height) / 2
        faceSize: root.faceSize
        effectName: PlasmaLogin.Settings.faceShader
    }

    // With AlwaysShowFace, everything below the user picture fades in and out instead of the whole screen.
    // The column with the prompt and the buttons has no name in SessionManagementScreen, so find it from the inside.
    property real promptOpacity: loginScreenUiVisible || !PlasmaLogin.Settings.alwaysShowFace ? 1 : 0
    Behavior on promptOpacity {
        NumberAnimation {
            duration: Kirigami.Units.longDuration
        }
    }
    readonly property Binding promptFade: Binding {
        target: passwordRow.parent?.parent?.parent ?? null
        property: "opacity"
        value: root.promptOpacity
        when: PlasmaLogin.Settings.alwaysShowFace
    }

    signal loginRequest(string username, string password)

    onUserSelected: {
        // Don't startLogin() here, because the signal is connected to the
        // Escape key as well, for which it wouldn't make sense to trigger
        // login.
        passwordBox.clear();
        focusFirstVisibleFormControl();
    }

    QQC2.StackView.onActivating: {
        // Controls are not visible yet.
        Qt.callLater(focusFirstVisibleFormControl);
    }

    function focusFirstVisibleFormControl() {
        const nextControl = (userNameInput.visible && !userNameInput.text
            ? userNameInput
            : (passwordBox.visible
                ? passwordBox
                : loginButton));
        // Using TabFocusReason, so that the loginButton gets the visual highlight.
        nextControl.forceActiveFocus(Qt.TabFocusReason);
    }

    /*
     * Login has been requested with the following username and password
     * If username field is visible, it will be taken from that, otherwise from the "name" property of the currentIndex
     */
    function startLogin() {
        const username = showUsernamePrompt ? userNameInput.text : userList.selectedUser
        const password = passwordBox.text

        footer.enabled = false
        mainStack.enabled = false
        userListComponent.userList.opacity = 0.75

        // This is partly because it looks nicer, but more importantly it
        // works round a Qt bug that can trigger if the app is closed with a
        // TextField focused.
        //
        // See https://bugreports.qt.io/browse/QTBUG-55460
        loginButton.forceActiveFocus();
        loginRequest(username, password);
    }

    PlasmaComponents3.TextField {
        id: userNameInput
        font.pointSize: fontSize + 1
        Layout.fillWidth: true

        text: ""
        visible: showUsernamePrompt
        focus: showUsernamePrompt
        placeholderText: i18nd("plasma_login", "Username")

        onAccepted: {
            if (root.loginScreenUiVisible) {
                passwordBox.forceActiveFocus()
            }
        }
    }

    RowLayout {
        id: passwordRow
        Layout.fillWidth: true

        PlasmaExtras.PasswordField {
            id: passwordBox
            font.pointSize: fontSize + 1
            Layout.fillWidth: true

            placeholderText: i18nd("plasma_login", "Password")
            focus: !showUsernamePrompt

            onAccepted: {
                if (root.loginScreenUiVisible) {
                    startLogin();
                }
            }

            visible: root.showUsernamePrompt || userList.currentItem.needsPassword

            Keys.onEscapePressed: {
                mainStack.currentItem.forceActiveFocus();
            }

            //if empty and left or right is pressed change selection in user switch
            //this cannot be in keys.onLeftPressed as then it doesn't reach the password box
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left && !text) {
                    userList.decrementCurrentIndex();
                    event.accepted = true
                }
                if (event.key === Qt.Key_Right && !text) {
                    userList.incrementCurrentIndex();
                    event.accepted = true
                }
            }

            Connections {
                target: PlasmaLogin.Authenticator

                function onLoginFailed() {
                    passwordBox.selectAll()
                    passwordBox.forceActiveFocus()
                }
            }
        }

        PlasmaComponents3.Button {
            id: loginButton
            Accessible.name: i18nd("plasma_login", "Log In")
            Layout.preferredHeight: passwordBox.implicitHeight
            Layout.preferredWidth: text.length === 0 ? loginButton.Layout.preferredHeight : -1

            icon.name: text.length === 0 ? (root.LayoutMirroring.enabled ? "go-previous" : "go-next") : ""

            text: root.showUsernamePrompt || userList.currentItem.needsPassword ? "" : i18n("Log In")
            onClicked: startLogin()
            Keys.onEnterPressed: clicked()
            Keys.onReturnPressed: clicked()
        }
    }

    SessionButton {
        Layout.fillWidth: true
    }

    // Synchronise state
    Item {
        id: sync

        readonly property bool isUserList: root.showUserList && !root.showUsernamePrompt

        // Login initial state
        Component.onCompleted: {
            if (sync.isUserList) {
                root.userList.currentIndex = PlasmaLogin.GreeterState.userListIndex;
                passwordBox.text = PlasmaLogin.GreeterState.userListPassword;
            } else {
                userNameInput.text = PlasmaLogin.StateConfig.lastLoggedInUser;
                passwordBox.text = PlasmaLogin.GreeterState.userPromptPassword;
                focusFirstVisibleFormControl();
            }

            passwordBox.showPassword = PlasmaLogin.GreeterState.showPassword;
        }

        // Login -> GreeterState
        Connections {
            target: root.userList

            function onCurrentIndexChanged() {
                if (!sync.isUserList) {
                    return;
                }

                if (PlasmaLogin.GreeterState.userListIndex != root.userList.currentIndex) {
                    PlasmaLogin.GreeterState.userListIndex = root.userList.currentIndex;
                }
            }
        }

        Connections {
            target: userNameInput

            function onTextChanged() {
                if (!sync.isUserList) {
                    if (PlasmaLogin.GreeterState.userPromptUsername != userNameInput.text) {
                        PlasmaLogin.GreeterState.userPromptUsername = userNameInput.text;
                    }
                }
            }
        }

        Connections {
            target: passwordBox

            function onTextChanged() {
                if (sync.isUserList) {
                    if (PlasmaLogin.GreeterState.userListPassword != passwordBox.text) {
                        PlasmaLogin.GreeterState.userListPassword = passwordBox.text;
                    }
                } else {
                    if (PlasmaLogin.GreeterState.userPromptPassword != passwordBox.text) {
                        PlasmaLogin.GreeterState.userPromptPassword = passwordBox.text;
                    }
                }
            }

            function onShowPasswordChanged() {
                if (PlasmaLogin.GreeterState.showPassword != passwordBox.showPassword) {
                    PlasmaLogin.GreeterState.showPassword = passwordBox.showPassword;
                }
            }
        }

        // GreeterState -> Login
        Connections {
            target: PlasmaLogin.GreeterState

            function onUserListIndexChanged() {
                if (!sync.isUserList) {
                    return;
                }

                if (root.userList.currentIndex != PlasmaLogin.GreeterState.userListIndex) {
                    root.userList.currentIndex = PlasmaLogin.GreeterState.userListIndex;
                }
            }

            function onUserListPasswordChanged() {
                if (!sync.isUserList) {
                    return;
                }

                if (passwordBox.text != PlasmaLogin.GreeterState.userListPassword) {
                    passwordBox.text = PlasmaLogin.GreeterState.userListPassword;
                }
            }

            function onUserPromptUsernameChanged() {
                if (sync.isUserList) {
                    return;
                }

                if (userNameInput.text != PlasmaLogin.GreeterState.userPromptUsername) {
                    userNameInput.text = PlasmaLogin.GreeterState.userPromptUsername;
                }
            }

            function onUserPromptPasswordChanged() {
                if (sync.isUserList) {
                    return;
                }

                if (passwordBox.text != PlasmaLogin.GreeterState.userPromptPassword) {
                    passwordBox.text = PlasmaLogin.GreeterState.userPromptPassword;
                }
            }

            function onShowPasswordChanged() {
                if (passwordBox.showPassword != PlasmaLogin.GreeterState.showPassword) {
                    passwordBox.showPassword = PlasmaLogin.GreeterState.showPassword;
                }
            }
        }
    }
}
