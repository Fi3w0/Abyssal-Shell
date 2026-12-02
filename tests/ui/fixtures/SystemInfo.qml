pragma Singleton
import QtQuick
QtObject {
    property string netType: "wifi"; property string netName: "Test"; property int wifiSignal: 75
    property int cpuPct: 5; property var cpuHistory: [5, 20, 60, 10]
    property int ramUsedMb: 3072; property int ramTotalMb: 14336; property real cpuTemp: 52
    property bool hasBattery: true; property int batteryPct: 57; property bool charging: false
    property bool processWatch: false; property int processCount: 5
    property var processes: [{ pid: 1, name: "gslapper", cpu: 26.9, rssMb: 197 }, { pid: 2, name: "kitty", cpu: 0.7, rssMb: 221 }]
    property var calls: []
    function refreshFast() {}
    function openMonitor(command, inTerminal) { calls = calls.concat([["openMonitor", command || "", inTerminal]]) }
}
