pragma Singleton
import QtQuick
QtObject {
    property var panels: []
    function panelsFor(output) { return panels }
}
