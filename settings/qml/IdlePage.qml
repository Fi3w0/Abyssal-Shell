import QtQuick

// Screen blanking and lock timeouts.
JsonForm {
    width: parent.width
    documentId: "idle"
    fields: [
        { title: "Blank screen after (minutes)", hint: "0 means never. Screen blanking does not power off the display.", key: "blank", kind: "number", fallback: 0, max: 1440 },
        { title: "Lock after (minutes)", hint: "0 means never. Caffeine pauses the idle timers.", key: "lock", kind: "number", fallback: 0, max: 1440 }
    ]
}
