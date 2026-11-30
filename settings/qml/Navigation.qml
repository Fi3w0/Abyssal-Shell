pragma Singleton
import QtQuick
QtObject {
    property string target: ""
    property string page: ""
    signal reveal(var item)
    signal openPage(string page)
    function jump(row) { target = row.id || ""; openPage(row.page); }
}
