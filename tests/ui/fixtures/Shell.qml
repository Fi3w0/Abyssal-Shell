pragma Singleton
import QtQuick
QtObject { property var detail: null; property bool editing: false; property var calls: []; function toggleDetail(o, e, p) { calls = calls.concat([["toggleDetail", p]]) } function openPage(p) { calls = calls.concat([["openPage", p]]) } }
