#include "ConfigStore.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>

namespace {
const QStringList snapshotDocuments{"appearance", "settings", "layout",
                                    "wallpaper",  "updates",  "notifications",
                                    "idle",       "autostart"};
QJsonObject setPath(QJsonObject object, QStringList path, QJsonValue value) {
  const auto key = path.takeFirst();
  object[key] = path.isEmpty()
                    ? value
                    : QJsonValue(setPath(object[key].toObject(), path, value));
  return object;
}
QJsonObject merge(QJsonObject current, const QJsonObject &preset) {
  for (auto it = preset.begin(); it != preset.end(); ++it)
    current[it.key()] =
        it->isObject() && current[it.key()].isObject()
            ? QJsonValue(merge(current[it.key()].toObject(), it->toObject()))
            : QJsonValue(it.value());
  return current;
}
} // namespace
bool ConfigStore::validSetup(const QJsonObject &data, QString &error) {
  if (data["format"] != "abyssal-setup" || data["version"].toInt() != 1 ||
      !data["documents"].isObject() || !data["desktop"].isObject() ||
      !data["theme"].isObject()) {
    error = "Choose an Abyssal whole-desktop preset (version 1).";
    return false;
  }
  const auto docs = data["documents"].toObject();
  for (auto it = docs.begin(); it != docs.end(); ++it)
    if (!snapshotDocuments.contains(it.key()) || !it->isObject()) {
      error = "The preset contains an unsupported document.";
      return false;
    }
  return validTheme(data["theme"].toObject(), error);
}
QVariantList ConfigStore::setupPresets() const {
  QVariantList result;
  for (const auto &doc : m_docs) {
    if (!doc.id.startsWith("setup-preset:"))
      continue;
    const auto data = json(doc);
    QString error;
    if (validSetup(data, error))
      result << QVariantMap{{"id", doc.id.mid(13)},
                            {"name", data["name"].toString(doc.label)}};
  }
  return result;
}
QString ConfigStore::saveSetupPreset(QString name) {
  Edit edit(*this, "Save whole-desktop preset");
  name = name.trimmed();
  if (name.isEmpty() || name.size() > 80 ||
      name.contains(QRegularExpression("[\\x00-\\x1f\\x7f]"))) {
    report("Give the preset a name between 1 and 80 characters.");
    return {};
  }
  QString id =
      name.toLower().replace(QRegularExpression("[^a-z0-9]+"), "-").left(48);
  if (id.isEmpty() || id == "-")
    id = "setup";
  const auto stem = id;
  for (int suffix = 2;
       m_docs.contains("setup-preset:" + id) ||
       QFileInfo::exists(m_home + "/abyssal/setup-presets/" + id + ".json");
       ++suffix)
    id = stem + "-" + QString::number(suffix);
  QJsonObject docs, desktop;
  for (const auto &key : snapshotDocuments)
    if (m_docs.contains(key) && !json(m_docs[key]).isEmpty())
      docs[key] = json(m_docs[key]);
  for (const auto &row : settingsIndex()) {
    const auto spec = row.toMap();
    const auto document = spec["document"].toString();
    if (snapshotDocuments.contains(document) && spec["default"].isValid() &&
        !spec["default"].isNull()) {
      const auto key = spec["key"].toString();
      const auto fallback = document == "settings"
                                ? value("theme:" + activeThemeId(),
                                        "settingsLook." + key, spec["default"])
                                : spec["default"];
      docs[document] =
          setPath(docs[document].toObject(), key.split('.'),
                  QJsonValue::fromVariant(value(document, key, fallback)));
    }
    if (spec["document"].toString() != "desktop")
      continue;
    const auto current = desktopValue(spec["key"].toString(), spec["default"]);
    if (current.isValid() && !current.isNull())
      desktop[spec["key"].toString()] = QJsonValue::fromVariant(current);
  }
  const QJsonObject data{
      {"format", "abyssal-setup"},
      {"version", 1},
      {"name", name},
      {"documents", docs},
      {"desktop", desktop},
      {"theme", json(m_docs.value("theme:" + activeThemeId()))}};
  QString error;
  if (!validSetup(data, error)) {
    report(error);
    return {};
  }
  load("setup-preset:" + id, name,
       m_home + "/abyssal/setup-presets/" + id + ".json");
  setText("setup-preset:" + id,
          QString::fromUtf8(QJsonDocument(data).toJson()));
  report("Desktop preset added to the draft. Save changes to keep it.");
  return id;
}
QVariantList ConfigStore::setupPresetChanges(QString id) const {
  const auto data = json(m_docs.value("setup-preset:" + id));
  QString error;
  if (!validSetup(data, error))
    return {};
  QVariantList changes;
  const auto docs = data["documents"].toObject();
  for (auto it = docs.begin(); it != docs.end(); ++it)
    if (merge(json(m_docs.value(it.key())), it->toObject()) !=
        json(m_docs.value(it.key())))
      changes << QVariantMap{{"label", m_docs.value(it.key()).label},
                             {"scope", "Abyssal preferences"}};
  const auto desktop = data["desktop"].toObject();
  for (auto it = desktop.begin(); it != desktop.end(); ++it)
    if (desktopValue(it.key()) != it->toVariant())
      changes << QVariantMap{{"label", it.key()}, {"scope", "TideWM"}};
  if (data["theme"].toObject() !=
      json(m_docs.value("theme:" + activeThemeId())))
    changes << QVariantMap{{"label", "Colours and theme"},
                           {"scope", "New editable theme"}};
  return changes;
}
bool ConfigStore::loadSetupPreset(QString id) {
  Edit edit(*this, "Load whole-desktop preset");
  const auto before = m_docs;
  const auto data = json(m_docs.value("setup-preset:" + id));
  QString error;
  if (!validSetup(data, error)) {
    report(error);
    return false;
  }
  const auto docs = data["documents"].toObject();
  for (auto it = docs.begin(); it != docs.end(); ++it) {
    if (!m_docs.contains(it.key()) || m_docs[it.key()].readOnly) {
      error = "A preset destination is unavailable or read only.";
      break;
    }
    auto candidate = m_docs[it.key()];
    candidate.draft = QString::fromUtf8(
        QJsonDocument(merge(json(candidate), it->toObject())).toJson());
    if (!validate(candidate, error))
      break;
    setText(it.key(), candidate.draft);
  }
  const auto desktop = data["desktop"].toObject();
  for (auto it = desktop.begin(); error.isEmpty() && it != desktop.end(); ++it)
    if (!setDesktopValue(it.key(), it->toVariant()))
      error = "Unsupported desktop preference in preset: " + it.key();
  if (error.isEmpty()) {
    const auto theme = createPreset(
        "theme", data["name"].toString("Desktop preset") + " theme",
        data["theme"].toObject());
    if (theme.isEmpty())
      error = message();
  }
  if (!error.isEmpty()) {
    m_docs = before;
    m_waveCacheValid = false;
    emit changed();
    report(error);
    return false;
  }
  report("Desktop preset loaded into the draft. Review and Save changes to "
         "apply.");
  return true;
}
bool ConfigStore::exportSetupPreset(QString id, QUrl path) {
  const auto data = json(m_docs.value("setup-preset:" + id));
  QString error;
  if (!path.isLocalFile() || QFileInfo(path.toLocalFile()).isSymLink() ||
      !validSetup(data, error)) {
    report("Choose a regular local file for a valid desktop preset.");
    return false;
  }
  QSaveFile file(path.toLocalFile());
  const auto bytes = QJsonDocument(data).toJson();
  if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() ||
      !file.commit()) {
    report("Could not export the preset.");
    return false;
  }
  report("Desktop preset exported.");
  return true;
}
QString ConfigStore::importSetupPreset(QUrl path) {
  Edit edit(*this, "Import desktop preset");
  QFile file(path.toLocalFile());
  if (!path.isLocalFile() || !file.open(QIODevice::ReadOnly) ||
      file.size() > 2 * 1024 * 1024) {
    report("Choose a local preset smaller than 2 MiB.");
    return {};
  }
  const auto data = QJsonDocument::fromJson(file.readAll()).object();
  QString error;
  if (!validSetup(data, error)) {
    report(error);
    return {};
  }
  const auto before = m_docs;
  const auto id = saveSetupPreset(data["name"].toString("Imported desktop"));
  if (id.isEmpty())
    return {};
  setText("setup-preset:" + id,
          QString::fromUtf8(QJsonDocument(data).toJson()));
  // Validate all fields by loading into a temporary draft, then restore it.
  const auto imported = m_docs;
  if (!loadSetupPreset(id)) {
    m_docs = before;
    m_waveCacheValid = false;
    emit changed();
    return {};
  }
  m_docs = imported;
  m_waveCacheValid = false;
  emit changed();
  report("Desktop preset imported into the draft. Save changes to keep it.");
  return id;
}
