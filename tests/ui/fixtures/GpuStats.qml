pragma Singleton
import QtQuick
QtObject {
    property var samples: [{ id: "amd", name: "Radeon Vega", usage: 20, temperature: 45, suspended: false }]
    function device(id) { return samples[0] || null }
}
