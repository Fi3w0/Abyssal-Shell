pragma Singleton

import QtQuick
import Quickshell
import "../components/WidgetSchema.js" as Schema

// Every widget a panel can hold. Any widget works on any panel (taskbar,
// top bar, dock, vertical); how that looks is the user's call. The edit
// mode's sidebar lists these; `available` false greys a widget out there and
// hides it on the panel. `options` are edited by clicking the widget in edit
// mode: [{ key, label, values: [[value, label], ...], default }].
Singleton {
    id: root

    readonly property var categories: [
        ["all", "All"], ["tidewm", "TideWM"], ["system", "System"], ["status", "Status"],
        ["shell", "Shell"], ["layout", "Layout"]
    ]

    readonly property var registry: Schema.registry

    function url(id) {
        const w = registry[id]
        return w && w.file ? Qt.resolvedUrl("../widgets/" + w.file) : ""
    }

    function name(id) {
        return registry[id] ? registry[id].name : id
    }

    function available(id) {
        const w = registry[id]
        if (!w) return false
        if (w.laptop) return SystemInfo.hasBattery
        return true
    }

    function options(id) { return Schema.options(id) }

    function optionValue(item, opt) {
        return item && item[opt.key] !== undefined ? item[opt.key] : opt.default
    }
}
