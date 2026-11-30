#include "ConfigStore.h"
#include <QFile>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>

QVariantList ConfigStore::widgetCatalog() const {
  if (m_widgetLoaded)
    return m_widgetCatalog;
  m_widgetLoaded = true;
  QFile file(m_root + "/components/WidgetSchema.js");
  if (!file.open(QIODevice::ReadOnly))
    return {};
  auto source = QString::fromUtf8(file.readAll());
  source.remove(".pragma library");
  QJSEngine engine;
  if (engine.evaluate(source, file.fileName()).isError())
    return {};
  const auto registry =
      engine.globalObject().property("registry").toVariant().toMap();
  const auto options = engine.globalObject().property("options");
  for (auto widget = registry.cbegin(); widget != registry.cend(); ++widget) {
    auto row = widget.value().toMap();
    row["id"] = widget.key();
    row["options"] = options.call({widget.key()}).toVariant();
    m_widgetCatalog << row;
  }
  return m_widgetCatalog;
}
bool ConfigStore::editPanelItems(QString output, int index,
                                 QVariantList items) {
  Edit edit(*this, "Arrange panel widgets");
  items = fromUi(items).toList();
  auto monitors = value("layout", "monitors").toMap();
  auto monitor = monitors.value(output, monitors.value("*")).toMap();
  auto panels = monitor["panels"].toList();
  if (index < 0 || index >= panels.size())
    return false;
  auto panel = panels[index].toMap();
  panel["items"] = items;
  panels[index] = panel;
  monitor["panels"] = panels;
  monitors[output] = monitor;
  auto layout = json(m_docs.value("layout"));
  layout["version"] = 2;
  layout["monitors"] = QJsonObject::fromVariantMap(monitors);
  QString error;
  if (!validLayout(layout, error)) {
    report(error);
    return false;
  }
  setText("layout", QString::fromUtf8(QJsonDocument(layout).toJson()));
  return true;
}
QVariant ConfigStore::savedPanelValue(QString output, int panel, QString key,
                                      QVariant fallback) const {
  const auto monitors =
      QJsonDocument::fromJson(m_docs.value("layout").original.toUtf8())
          .object()["monitors"]
          .toObject();
  const auto monitor = monitors.contains(output) ? monitors[output].toObject()
                                                 : monitors["*"].toObject();
  const auto entries = monitor["panels"].toArray();
  if (panel < 0 || panel >= entries.size())
    return fallback;
  return entries[panel].toObject().value(key).toVariant().isValid()
             ? entries[panel].toObject()[key].toVariant()
             : fallback;
}

QVariantList ConfigStore::gpuChoices() const {
  QVariantList choices{QVariantMap{{"value", "auto"}, {"label", "Automatic"}}};
  QProcess probe;
  probe.start("python3", {m_root + "/scripts/gpu-stats.py"});
  if (!probe.waitForFinished(3000) || probe.exitCode())
    return choices;
  for (const auto &value :
       QJsonDocument::fromJson(probe.readAllStandardOutput()).array()) {
    const auto device = value.toObject();
    if (!device["id"].toString().isEmpty())
      choices << QVariantMap{{"value", device["id"].toString()},
                             {"label", device["name"].toString() + " · " +
                                           device["pci"].toString()}};
  }
  return choices;
}
