import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Item {
    id: full
    property var m

    readonly property real u: Kirigami.Units.gridUnit
    readonly property real pad: Kirigami.Units.largeSpacing * 1.5
    readonly property color subtle: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.07)

    Layout.minimumWidth: u * 23
    Layout.preferredWidth: u * 23
    Layout.minimumHeight: col.implicitHeight + pad * 2
    Layout.preferredHeight: Layout.minimumHeight
    Layout.maximumHeight: Layout.minimumHeight

    // ---- building blocks ---------------------------------------------------
    component SectionTitle: PlasmaComponents.Label {
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.8
        opacity: 0.55
        Layout.topMargin: Kirigami.Units.smallSpacing
    }

    component Field: ColumnLayout {
        property alias label: l.text
        property alias value: v.text
        property alias valueColor: v.color
        spacing: 0
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        PlasmaComponents.Label {
            id: l
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
            opacity: 0.6
        }
        PlasmaComponents.Label {
            id: v
            font.features: { "tnum": 1 }
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    component Tile: Rectangle {
        property string title
        property string value
        property string detail
        property color accent: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: tc.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.07)
        ColumnLayout {
            id: tc
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.largeSpacing }
            spacing: 0
            PlasmaComponents.Label {
                text: title
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                opacity: 0.6
            }
            PlasmaComponents.Label {
                text: value
                color: accent
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.4
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            PlasmaComponents.Label {
                text: detail
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                opacity: 0.6
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }

    component LegendDot: RowLayout {
        property alias text: lt.text
        property color dot
        spacing: Kirigami.Units.smallSpacing
        Rectangle { width: 8; height: 8; radius: 4; color: dot }
        PlasmaComponents.Label { id: lt; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85; opacity: 0.7 }
    }

    // ---- layout ------------------------------------------------------------
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: full.pad }
        spacing: Kirigami.Units.largeSpacing

        // Header: big live wattage + percentage
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 0
                PlasmaComponents.Label {
                    text: m.headline
                    color: m.stateColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2.3
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                PlasmaComponents.Label {
                    text: m.subline
                    opacity: 0.7
                }
                RowLayout {
                    // Read-only fallback when the profile selector isn't available
                    visible: m.profileIcon !== "" && !m.canSwitchProfile
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        source: m.profileIcon
                        isMask: true
                        color: Kirigami.Theme.textColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        opacity: 0.7
                    }
                    PlasmaComponents.Label {
                        text: i18n("Power profile: %1", m.profileName)
                        opacity: 0.7
                    }
                }
            }
            Item { Layout.fillWidth: true }
            ColumnLayout {
                spacing: 0
                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignRight
                    text: m.percent + "%"
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignRight
                    text: isNaN(m.energyNowWh) ? "" : m.energyNowWh.toFixed(1) + " / " + m.energyFullWh.toFixed(1) + " Wh"
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                    font.features: { "tnum": 1 }
                    opacity: 0.6
                }
            }
        }

        // Charge level bar
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: -Kirigami.Units.smallSpacing
            implicitHeight: 6
            radius: 3
            color: full.subtle
            Rectangle {
                width: parent.width * Math.min(100, m.percent) / 100
                height: parent.height
                radius: 3
                color: m.charging ? Kirigami.Theme.positiveTextColor
                     : m.discharging && m.percent <= 20 ? Kirigami.Theme.negativeTextColor
                     : m.discharging ? Kirigami.Theme.neutralTextColor
                     : Kirigami.Theme.highlightColor
                Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration } }
            }
        }

        // Power profile selector (segmented control)
        Rectangle {
            id: seg
            visible: m.canSwitchProfile
            Layout.fillWidth: true
            implicitHeight: Math.round(Kirigami.Units.gridUnit * 2.1)
            radius: Kirigami.Units.cornerRadius
            color: full.subtle
            readonly property var choices: m.pp ? ["power-saver", "balanced", "performance"].filter(p => m.pp.profiles.indexOf(p) >= 0) : []
            RowLayout {
                anchors { fill: parent; margins: 3 }
                spacing: 3
                Repeater {
                    model: seg.choices
                    delegate: Rectangle {
                        id: opt
                        required property string modelData
                        readonly property bool active: m.powerProfile === modelData
                        readonly property bool blocked: modelData === "performance" && m.pp !== null && m.pp.inhibitionReason !== ""
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        radius: Math.max(2, Kirigami.Units.cornerRadius - 2)
                        color: active ? Kirigami.Theme.highlightColor
                             : optMouse.containsMouse ? Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.12)
                             : "transparent"
                        opacity: blocked ? 0.4 : 1
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: Kirigami.Units.smallSpacing
                            Kirigami.Icon {
                                source: m.iconFor(opt.modelData)
                                isMask: true
                                color: opt.active ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            }
                            PlasmaComponents.Label {
                                text: m.nameFor(opt.modelData)
                                color: opt.active ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                font.weight: opt.active ? Font.DemiBold : Font.Normal
                            }
                        }
                        MouseArea {
                            id: optMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !opt.blocked && !opt.active
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: m.setProfile(opt.modelData)
                        }
                    }
                }
            }
        }
        // Why a profile is unavailable, reduced, or held by an app
        PlasmaComponents.Label {
            visible: text !== ""
            Layout.fillWidth: true
            Layout.topMargin: -Kirigami.Units.smallSpacing
            wrapMode: Text.WordWrap
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
            color: m.pp && m.pp.profileError ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.neutralTextColor
            text: {
                if (!m.canSwitchProfile) return "";
                const notes = [];
                if (m.pp.profileError) notes.push(i18n("Couldn't switch profile: %1", m.pp.profileError));
                if (m.pp.inhibitionReason) notes.push(i18n("Performance mode is unavailable because %1.", m.reasonText(m.pp.inhibitionReason)));
                if (m.pp.degradationReason && m.powerProfile === "performance")
                    notes.push(i18n("Performance may be reduced because %1.", m.reasonText(m.pp.degradationReason)));
                // A list of { name, icon, reason, profile } maps: powerdevil's
                // PowerProfilesControl resolves the app ID to a display name.
                const holds = m.pp.profileHolds || [];
                for (let i = 0; i < holds.length; i++) {
                    const h = holds[i];
                    if (!h || !h.profile) continue;
                    notes.push(i18n("%1 is holding %2%3.", h.name || i18n("An app"),
                                    m.nameFor(h.profile), h.reason ? " (" + h.reason + ")" : ""));
                }
                return notes.join("\n");
            }
        }

        // Sleep and screen locking
        ColumnLayout {
            visible: m.inh !== null
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents.Label {
                    text: i18n("Block sleep and screen locking")
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                PlasmaComponents.Switch {
                    id: sleepSwitch
                    checked: m.sleepBlocked
                    onToggled: {
                        m.toggleSleepBlock();
                        checked = Qt.binding(() => m.sleepBlocked);
                    }
                }
            }
            PlasmaComponents.Label {
                visible: m.inh !== null && (m.inh.isManuallyInhibitedError || (m.sleepBlocked && m.inh.isLidPresent && m.inh.triggersLidAction))
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                color: m.inh && m.inh.isManuallyInhibitedError ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                opacity: m.inh && m.inh.isManuallyInhibitedError ? 1 : 0.6
                text: m.inh && m.inh.isManuallyInhibitedError ? i18n("Couldn't block sleep and screen locking.")
                                                              : i18n("Closing the lid will still put the laptop to sleep.")
            }
            // Apps currently asking to block sleep (video players, calls, downloads...)
            Repeater {
                model: m.inh ? m.inh.requestedInhibitions : []
                delegate: RowLayout {
                    id: blocker
                    required property var modelData
                    visible: modelData.active
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing * 2
                    opacity: modelData.allowed ? 1 : 0.55
                    Kirigami.Icon {
                        source: blocker.modelData.icon || "dialog-information"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            text: blocker.modelData.allowed
                                  ? i18n("%1 is blocking sleep", blocker.modelData.prettyName || blocker.modelData.appName)
                                  : i18n("%1 is not allowed to block sleep", blocker.modelData.prettyName || blocker.modelData.appName)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        PlasmaComponents.Label {
                            visible: text !== ""
                            text: blocker.modelData.reason
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                            opacity: 0.6
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                    PlasmaComponents.ToolButton {
                        text: blocker.modelData.allowed ? i18n("Unblock") : i18n("Allow")
                        onClicked: m.inh.setInhibitionAllowed(blocker.modelData.appName, blocker.modelData.reason, !blocker.modelData.allowed)
                    }
                }
            }
        }

        // Power flow tiles
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Tile {
                title: i18n("Charger")
                value: m.pluggedIn ? (isNaN(m.chargerMaxW) ? i18n("AC") : Math.round(m.chargerMaxW) + " W") : "—"
                detail: !m.pluggedIn ? i18n("Unplugged")
                      : isNaN(m.contractV) ? i18n("Connected")
                      : m.contractV.toFixed(0) + " V · " + (Math.abs(m.contractA * 10 - Math.round(m.contractA * 10)) > 0.01 ? m.contractA.toFixed(2) : m.contractA.toFixed(1)) + " A"
                opacity: m.pluggedIn ? 1 : 0.55
            }
            Tile {
                title: i18n("System")
                value: m.fmtW(m.systemW)
                detail: m.psysAvailable ? i18n("whole laptop") : m.discharging ? i18n("from battery") : i18n("unavailable")
                accent: Kirigami.Theme.highlightColor
            }
            Tile {
                title: i18n("Battery")
                value: m.charging || m.discharging ? m.fmtSigned(m.batteryW) : "0.0 W"
                detail: m.charging ? i18n("charging") : m.discharging ? i18n("discharging") : i18n("idle")
                accent: m.stateColor
            }
        }

        // Live chart
        RowLayout {
            Layout.fillWidth: true
            SectionTitle { text: i18n("Last 10 minutes") }
            Item { Layout.fillWidth: true }
            LegendDot { text: i18n("Battery"); dot: m.stateColor }
            LegendDot { text: i18n("System"); dot: Kirigami.Theme.highlightColor; visible: m.psysAvailable || m.discharging }
        }
        Chart {
            Layout.fillWidth: true
            Layout.preferredHeight: full.u * 5
            seriesA: m.historyBattery
            seriesB: m.historySystem
            capacity: m.historyLength
            colorA: m.stateColor
        }

        // Apps using the most power
        RowLayout {
            visible: m.appPower.active && !m.appPower.failed
            Layout.fillWidth: true
            SectionTitle { text: i18n("Using the most power") }
            Item { Layout.fillWidth: true }
            PlasmaComponents.Label {
                text: i18n("estimated")
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                opacity: 0.6
            }
        }
        ColumnLayout {
            id: appList
            visible: m.appPower.active && !m.appPower.failed
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            readonly property real rowH: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing
            // Keep the tallest size reached since opening, so the popup doesn't jump around
            Layout.minimumHeight: (Math.max(1, m.appPower.maxRows) + 1) * (rowH + spacing) - spacing
            PlasmaComponents.Label {
                visible: !m.appPower.measured || m.appPower.topApps.length === 0
                Layout.preferredHeight: appList.rowH
                verticalAlignment: Text.AlignVCenter
                text: m.appPower.measured ? i18n("No app is using much power") : i18n("Measuring…")
                opacity: 0.7
            }
            Repeater {
                model: m.appPower.topApps.length
                delegate: RowLayout {
                    id: appRow
                    required property int index
                    readonly property var app: m.appPower.topApps[index] || ({ name: "", icon: "", watts: NaN })
                    Layout.fillWidth: true
                    Layout.preferredHeight: appList.rowH
                    spacing: Kirigami.Units.smallSpacing * 2
                    Kirigami.Icon {
                        source: appRow.app.icon || "application-x-executable"
                        fallback: "application-x-executable"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    }
                    PlasmaComponents.Label {
                        text: appRow.app.name
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    PlasmaComponents.Label {
                        visible: m.appPower.hasWatts
                        text: "~" + m.fmtW(appRow.app.watts)
                        font.features: { "tnum": 1 }
                    }
                }
            }
            RowLayout {
                visible: m.appPower.measured && m.appPower.hasWatts
                Layout.fillWidth: true
                Layout.preferredHeight: appList.rowH
                opacity: 0.6
                PlasmaComponents.Label {
                    text: i18n("Screen, Wi-Fi & other")
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                PlasmaComponents.Label {
                    text: "~" + m.fmtW(m.appPower.otherW)
                    font.features: { "tnum": 1 }
                }
            }
            Item { Layout.fillHeight: true }
        }

        // Battery details
        SectionTitle { text: i18n("Battery") }
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing * 2
            Field {
                label: i18n("Health")
                value: isNaN(m.healthPct) ? "—" : Math.round(m.healthPct) + "% · " + m.condition
                valueColor: m.healthPct < 60 ? Kirigami.Theme.negativeTextColor
                          : m.healthPct < 80 ? Kirigami.Theme.neutralTextColor
                          : Kirigami.Theme.textColor
            }
            Field { label: i18n("Cycles"); value: m.cycles >= 0 ? m.cycles : "—" }
            Field { label: i18n("Temperature"); value: isNaN(m.tempC) ? "—" : m.tempC.toFixed(1) + " °C" }
            Field {
                label: i18n("Capacity")
                value: isNaN(m.energyFullWh) ? "—" : i18n("%1 Wh (design %2)", m.energyFullWh.toFixed(1), m.energyDesignWh.toFixed(1))
                Layout.columnSpan: 2
                Layout.preferredWidth: 2
            }
            Field {
                label: i18n("Voltage · current")
                value: isNaN(m.voltage) ? "—" : m.voltage.toFixed(2) + " V · " + (isNaN(m.current) ? "—" : m.current.toFixed(2) + " A")
            }
        }

        // Charger details
        SectionTitle { text: i18n("Charger"); visible: m.pluggedIn }
        GridLayout {
            visible: m.pluggedIn
            Layout.fillWidth: true
            columns: 3
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing * 2
            Field {
                label: i18n("Negotiated")
                value: isNaN(m.negotiatedW) ? "—" : Math.round(m.negotiatedW) + " W"
            }
            Field {
                label: i18n("Protocol")
                value: m.pdos.length ? "USB-PD" + (m.pdRevision ? " " + m.pdRevision : "") : (m.pluggedIn ? i18n("AC") : "—")
            }
            Field {
                label: i18n("Port")
                value: m.portLabel
            }
            Field {
                label: i18n("Charger offers")
                value: m.profilesText()
                Layout.columnSpan: 3
                Layout.preferredWidth: 3
            }
            Field {
                visible: m.session !== null && m.session.n > 0
                label: i18n("This session")
                value: m.session && m.session.n > 0
                       ? i18n("avg %1 · peak %2 · %3% → %4%",
                              m.fmtW(m.session.sum / m.session.n), m.fmtW(m.session.peak),
                              m.session.startPct, m.session.endPct)
                       : ""
                Layout.columnSpan: 3
                Layout.preferredWidth: 3
            }
        }

        // Other devices' batteries (mouse, keyboard, headset...)
        SectionTitle { text: i18n("Devices"); visible: m.devices.length > 0 }
        Repeater {
            model: m.devices.length
            delegate: RowLayout {
                id: dev
                required property int index
                readonly property var d: m.devices[index]
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing * 2
                Kirigami.Icon {
                    source: ({ mouse: "input-mouse", keyboard: "input-keyboard", headset: "audio-headset",
                               headphones: "audio-headphones", speakers: "audio-speakers", phone: "smartphone",
                               tablet: "input-tablet", touchpad: "input-touchpad", "gaming-input": "input-gamepad",
                               pen: "draw-freehand", "bluetooth-generic": "preferences-system-bluetooth" })[dev.d.kind] || "battery"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                PlasmaComponents.Label {
                    text: dev.d.model || dev.d.vendor || dev.d.kind
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                PlasmaComponents.Label {
                    visible: dev.d.state === "charging"
                    text: i18n("Charging")
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                    color: Kirigami.Theme.positiveTextColor
                }
                Rectangle {
                    Layout.preferredWidth: full.u * 3
                    implicitHeight: 4
                    radius: 2
                    color: full.subtle
                    Rectangle {
                        width: parent.width * Math.min(100, dev.d.percent) / 100
                        height: parent.height
                        radius: 2
                        color: dev.d.state === "charging" ? Kirigami.Theme.positiveTextColor
                             : dev.d.percent <= 20 ? Kirigami.Theme.negativeTextColor
                             : Kirigami.Theme.textColor
                        opacity: dev.d.state === "charging" || dev.d.percent <= 20 ? 1 : 0.6
                    }
                }
                PlasmaComponents.Label {
                    text: dev.d.percent + "%"
                    font.features: { "tnum": 1 }
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: full.u * 2.2
                }
            }
        }

        // Recent charging sessions
        SectionTitle { text: i18n("Recent charging"); visible: m.sessions.length > 0 }
        Repeater {
            model: Math.min(4, m.sessions.length)
            delegate: RowLayout {
                required property int index
                readonly property var modelData: m.sessions[m.sessions.length - 1 - index]
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                PlasmaComponents.Label {
                    text: m.fmtTime(modelData.start)
                    opacity: 0.7
                    Layout.preferredWidth: full.u * 5.5
                    font.features: { "tnum": 1 }
                }
                PlasmaComponents.Label {
                    text: m.chargerLabel(modelData.chargerW)
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                PlasmaComponents.Label {
                    text: modelData.startPct + "→" + modelData.endPct + "%"
                    opacity: 0.7
                    font.features: { "tnum": 1 }
                }
                PlasmaComponents.Label {
                    text: i18n("avg %1", m.fmtW(modelData.avg, 0))
                    font.features: { "tnum": 1 }
                    Layout.preferredWidth: full.u * 4
                    horizontalAlignment: Text.AlignRight
                }
            }
        }

        // Footer
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            PlasmaComponents.Label {
                visible: m.chargeLimit > 0 && m.chargeLimit < 100
                text: i18n("Charge limit: %1%", m.chargeLimit)
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                opacity: 0.6
            }
            Item { Layout.fillWidth: true }
            PlasmaComponents.ToolButton {
                text: i18n("Energy Saving Settings…")
                icon.name: "configure"
                onClicked: m.openEnergySettings()
            }
        }
    }
}
