pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var samples: []
    property var devices: []
    readonly property var choices: [{ value: "auto", label: "Automatic" }].concat(
        devices.map(d => ({ value: d.id, label: d.name + " · " + d.pci })))

    function device(id) {
        if (!id || id === "auto")
            return samples.find(d => d.usage !== null && !d.suspended) || samples[0] || null
        return samples.find(d => d.id === id) || null
    }

    // One long-lived helper prints a JSON sample every 10 s, instead of
    // starting python3 (and maybe nvidia-smi) per poll. If it dies, it is
    // started again after one interval, so a missing python3 costs no more
    // than the old poll did.
    Process {
        id: probe
        running: true
        command: ["python3", Quickshell.shellPath("scripts/gpu-stats.py"), "--watch", "10"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line)
                    if (!Array.isArray(data)) return
                    const metadata = data.map(d => ({ id: d.id, name: d.name, pci: d.pci }))
                    if (JSON.stringify(metadata) !== JSON.stringify(root.devices)) root.devices = metadata
                    root.samples = data
                } catch (e) { root.samples = [] }
            }
        }
        onExited: { root.samples = []; restart.start() }
    }
    Timer { id: restart; interval: 10000; onTriggered: probe.running = true }
}
