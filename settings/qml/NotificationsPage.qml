import QtQuick
import QtQuick.Layouts

// Notification toast timing, limits, Do Not Disturb and OSD position.
ColumnLayout {
    width: parent.width
    spacing: 16
    InlinePreview { previewType: "notifications" }
    JsonForm {
        Layout.fillWidth: true
        documentId: "notifications"
        fields: [
            { title: "Show notifications for", key: "toastDuration", kind: "slider", min: 1, max: 30, step: 0.1, scale: 0.001, unit: " s", fallback: 4200 },
            { title: "Maximum visible notifications", key: "maxToasts", kind: "number", min: 1, max: 10, fallback: 5 },
            { title: "Start in Do Not Disturb", key: "dnd", kind: "bool", fallback: false },
            { title: "Volume and keyboard popup position", key: "osdPosition", kind: "choice", fallback: "bottom", choices: ["top", "bottom", "left", "right"].map(v => ({value: v, label: v})) }
        ]
    }
}
