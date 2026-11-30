pragma Singleton
import QtQuick
QtObject {
    property string viewMode: "compact"
    property var ignore: []
    property bool firmware: true
    property bool flatpak: true
    function set(key, value) {
        if (key === "viewMode") viewMode = value
        else if (key === "ignore") ignore = value
        else if (key === "firmware") firmware = value
    }
}
