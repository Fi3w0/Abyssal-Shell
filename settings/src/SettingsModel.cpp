#include "ConfigStore.h"
#include "WaveSettings.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <algorithm>

namespace {
QVariant atPath(QJsonObject object, QString key, QVariant fallback = {}) {
  QJsonValue value(object);
  for (const auto &part : key.split('.'))
    value = value.toObject().value(part);
  return value.isUndefined() || value.isNull() ? fallback : value.toVariant();
}
QJsonObject erasePath(QJsonObject object, QStringList path) {
  const auto key = path.takeFirst();
  if (path.isEmpty())
    object.remove(key);
  else
    object[key] = erasePath(object[key].toObject(), path);
  return object;
}
QString contextId(QString type, QString output, int panel, int item,
                  QString key) {
  return type + ":" + QString::fromUtf8(output.toUtf8().toPercentEncoding()) +
         ":" + QString::number(panel) + ":" +
         (item >= 0 ? QString::number(item) + ":" : "") + key;
}
} // namespace

QVariantList ConfigStore::settingsIndex() const {
  if (m_indexValid)
    return m_indexCache;
  QMap<QString, QVariantMap> rows;
  for (const auto &page : desktopPages())
    for (const auto &group : page.toMap()["groups"].toList())
      for (const auto &entry : group.toMap()["rows"].toList()) {
        auto row = entry.toMap();
        row["id"] = "desktop." + row["key"].toString();
        row["document"] = "desktop";
        row["page"] = page.toMap()["id"];
        row["pageTitle"] = page.toMap()["title"];
        row["group"] = group.toMap()["title"];
        row["advanced"] = group.toMap()["advanced"].toBool();
        row["current"] = desktopValue(row["key"].toString(), row["default"]);
        rows[row["id"].toString()] = row;
      }
  QFile file(":/registry/settings.json");
  if (file.open(QIODevice::ReadOnly))
    for (const auto &entry : QJsonDocument::fromJson(file.readAll()).array()) {
      auto row = entry.toObject().toVariantMap();
      const auto document = row["document"].toString();
      if (document == "panel")
        continue;
      const auto actual =
          document == "theme" ? "theme:" + activeThemeId() : document;
      row["current"] = value(actual, row["key"].toString(), row["default"]);
      rows[row["id"].toString()] = row;
    }
  const auto monitors = value("layout", "monitors").toMap();
  const auto catalog = widgetCatalog();
  const QVariantMap panelDefaults{{"edge", "top"},    {"width", "islands"},
                                  {"size", 42},       {"align", "center"},
                                  {"length", 60},     {"look", "glass"},
                                  {"floating", true}, {"visibility", "always"}};
  for (auto output = monitors.cbegin(); output != monitors.cend(); ++output) {
    const auto panels = output.value().toMap()["panels"].toList();
    for (int p = 0; p < panels.size(); ++p) {
      const auto panel = panels[p].toMap();
      for (auto option = panelDefaults.cbegin(); option != panelDefaults.cend();
           ++option) {
        const auto id = contextId("panel", output.key(), p, -1, option.key());
        rows[id] = {
            {"id", id},
            {"page", "panels"},
            {"document", "panel"},
            {"key", option.key()},
            {"title",
             QString("Panel %1 · %2 · %3")
                 .arg(p + 1)
                 .arg(output.key(),
                      option.key() == "size" ? "Thickness" : option.key())},
            {"synonyms",
             "bar dock taskbar panel position shape surface thickness size"},
            {"output", output.key()},
            {"panel", p},
            {"default", option.key() == "edge" ? QVariant() : option.value()},
            {"current", panel.value(option.key(), option.value())}};
      }
      const auto items = panel["items"].toList();
      for (int i = 0; i < items.size(); ++i) {
        auto item = items[i].toMap();
        const auto widgetId = items[i].metaType().id() == QMetaType::QString
                                  ? items[i].toString()
                                  : item["id"].toString();
        for (const auto &widget : catalog) {
          const auto definition = widget.toMap();
          if (definition["id"].toString() != widgetId)
            continue;
          for (const auto &v : definition["options"].toList()) {
            const auto option = v.toMap();
            const auto key = option["key"].toString();
            const auto id = contextId("widget", output.key(), p, i, key);
            rows[id] = {{"id", id},
                        {"page", "widgets"},
                        {"document", "widget"},
                        {"key", key},
                        {"title", definition["name"].toString() + " · " +
                                      option["label"].toString()},
                        {"synonyms", widgetId + " widget panel " +
                                         definition["desc"].toString()},
                        {"output", output.key()},
                        {"panel", p},
                        {"item", i},
                        {"default", option["default"]},
                        {"current", item.value(key, option["default"])}};
          }
        }
      }
    }
  }
  QVariantList result;
  for (const auto &row : rows)
    result << row;
  m_indexCache = result;
  m_indexValid = true;
  return result;
}

bool ConfigStore::settingModified(QString id) const {
  for (const auto &entry : settingsIndex()) {
    const auto row = entry.toMap();
    if (row["id"].toString() != id)
      continue;
    const auto document = row["document"].toString(),
               key = row["key"].toString();
    if (document == "desktop")
      return row["current"] != savedDesktopValue(key, row["default"]);
    if (document == "page")
      return false;
    if (document == "panel" || document == "widget") {
      const auto monitors =
          QJsonDocument::fromJson(m_docs.value("layout").original.toUtf8())
              .object()["monitors"]
              .toObject();
      const auto output = row["output"].toString();
      auto panel = monitors.value(monitors.contains(output) ? output : "*")
                       .toObject()["panels"]
                       .toArray()
                       .at(row["panel"].toInt())
                       .toObject();
      if (document == "widget")
        panel = panel["items"].toArray().at(row["item"].toInt()).toObject();
      return row["current"] != panel.value(key).toVariant() &&
             row["current"] != (panel.contains(key) ? panel[key].toVariant()
                                                    : row["default"]);
    }
    const auto actual =
        document == "theme" ? "theme:" + activeThemeId() : document;
    return row["current"] != savedValue(actual, key, row["default"]);
  }
  return false;
}

QVariantList ConfigStore::findSettings(QString query) const {
  query = query.trimmed().toLower();
  if (query.isEmpty())
    return {};
  const QMap<QString, QString> synonyms{{"padding", "space gaps"},
                                        {"spacing", "space gaps"},
                                        {"transparency", "opacity glass"},
                                        {"hotkey", "shortcut"},
                                        {"hotkeys", "shortcut"},
                                        {"keybind", "shortcut"},
                                        {"language", "keyboard layouts"},
                                        {"bigger", "text size scale"},
                                        {"smaller", "text size scale"},
                                        {"brightness", "display"},
                                        {"volume", "sound"},
                                        {"mute", "sound"},
                                        {"wallpapers", "wallpaper"},
                                        {"rounded", "corner rounding"},
                                        {"speed", "duration repeat"}};
  const auto words =
      query.split(QRegularExpression("\\s+"), Qt::SkipEmptyParts);
  QList<QPair<int, QVariantMap>> hits;
  for (const auto &entry : settingsIndex()) {
    auto row = entry.toMap();
    const auto text = (row["title"].toString() + " " + row["hint"].toString() +
                       " " + row["synonyms"].toString() + " " +
                       row["key"].toString() + " " + row["group"].toString())
                          .toLower();
    int score = text.contains(query) ? 20 : 0;
    bool matches = true;
    for (const auto &word : words) {
      if (text.contains(word)) {
        score += 4;
        continue;
      }
      bool alias = false;
      for (const auto &alternative :
           synonyms.value(word).split(' ', Qt::SkipEmptyParts))
        if (text.contains(alternative)) {
          alias = true;
          break;
        }
      if (!alias) {
        matches = false;
        break;
      }
      ++score;
    }
    if (matches)
      hits.append({score, row});
  }
  std::stable_sort(hits.begin(), hits.end(), [](const auto &a, const auto &b) {
    return a.first > b.first;
  });
  QVariantList result;
  for (const auto &hit : hits) {
    result << hit.second;
    if (result.size() >= 30)
      break;
  }
  return result;
}

bool ConfigStore::changeSetting(const QVariantMap &spec, QVariant next) {
  const auto document = spec["document"].toString(),
             key = spec["key"].toString();
  if (document == "desktop")
    return setDesktopValue(key, next);
  if (document == "page")
    return false;
  if (document == "theme")
    return key.startsWith("colors.")
               ? setThemeColor(key.mid(7), next.toString())
               : setThemeOption(key, next);
  if (document == "panel" || document == "widget") {
    auto monitors = value("layout", "monitors").toMap();
    const auto output = spec["output"].toString();
    auto monitor = monitors[output].toMap();
    auto panels = monitor["panels"].toList();
    const int p = spec["panel"].toInt();
    if (p < 0 || p >= panels.size())
      return false;
    auto panel = panels[p].toMap();
    if (document == "panel")
      panel[key] = next;
    else {
      auto items = panel["items"].toList();
      const int i = spec["item"].toInt();
      if (i < 0 || i >= items.size())
        return false;
      auto item = items[i].toMap();
      if (items[i].metaType().id() == QMetaType::QString)
        item["id"] = items[i].toString();
      item[key] = next;
      items[i] = item;
      panel["items"] = items;
    }
    panels[p] = panel;
    monitor["panels"] = panels;
    monitors[output] = monitor;
    setValue("layout", "monitors", monitors);
    return true;
  }
  if (!m_docs.contains(document))
    return false;
  setValue(document, key, next);
  return value(document, key) == fromUi(next);
}

bool ConfigStore::revertDesktopKey(QString key) {
  for (auto it = m_docs.begin(); it != m_docs.end(); ++it) {
    if (!it.key().startsWith("wave:"))
      continue;
    QStringList originals;
    for (const auto &entry : WaveSettings::scan(it->original).entries)
      if (entry.key == key)
        originals << it->original.split('\n').value(entry.line);
    auto lines = it->draft.split('\n');
    const auto entries = WaveSettings::scan(it->draft).entries;
    int count = 0;
    for (const auto &entry : entries)
      if (entry.key == key)
        ++count;
    for (auto entry = entries.crbegin(); entry != entries.crend(); ++entry)
      if (entry->key == key) {
        --count;
        if (count < originals.size())
          lines[entry->line] = originals[count];
        else
          lines.removeAt(entry->line);
      }
    setText(it.key(), lines.join('\n'));
    if (originals.size() >
        std::count_if(entries.cbegin(), entries.cend(),
                      [&](const auto &e) { return e.key == key; }))
      for (const auto &entry : WaveSettings::scan(it->original).entries)
        if (entry.key == key)
          setText(it.key(), WaveSettings::set(it->draft, key, entry.value));
  }
  const auto managed = "wave:" + m_home + "/tidewm/abyssal-settings.wave";
  const auto main = "wave:" + m_home + "/tidewm/config.wave";
  if (m_docs.contains(managed) && !m_docs[managed].existed &&
      WaveSettings::scan(m_docs[managed].draft).entries.isEmpty()) {
    m_docs[managed].draft = "{}\n";
    if (m_docs.contains(main) &&
        !m_docs[main].original.contains("abyssal-settings.wave")) {
      auto lines = m_docs[main].draft.split('\n');
      for (int i = lines.size() - 1; i >= 0; --i)
        if (lines[i].trimmed() == "include \"abyssal-settings.wave\"")
          lines.removeAt(i);
      m_docs[main].draft = lines.join('\n');
      if (!m_docs[main].existed && m_docs[main].draft.trimmed().isEmpty())
        m_docs[main].draft = "{}\n";
    }
  }
  m_waveCacheValid = false;
  emit changed();
  return true;
}

bool ConfigStore::revertSetting(QString settingId) {
  Edit edit(*this, "Revert setting");
  for (const auto &entry : settingsIndex()) {
    const auto row = entry.toMap();
    if (row["id"].toString() != settingId)
      continue;
    const auto document = row["document"].toString(),
               key = row["key"].toString();
    if (document == "desktop")
      return revertDesktopKey(key);
    if (document == "page")
      return false;
    if (document == "panel" || document == "widget") {
      const auto monitors =
          QJsonDocument::fromJson(m_docs.value("layout").original.toUtf8())
              .object()["monitors"]
              .toObject();
      const auto output = row["output"].toString();
      auto panel = monitors.value(monitors.contains(output) ? output : "*")
                       .toObject()["panels"]
                       .toArray()
                       .at(row["panel"].toInt())
                       .toObject();
      if (document == "widget")
        panel = panel["items"].toArray().at(row["item"].toInt()).toObject();
      return changeSetting(row, panel.value(key).toVariant().isValid()
                                    ? panel.value(key).toVariant()
                                    : row["default"]);
    }
    const auto actual =
        document == "theme" ? "theme:" + activeThemeId() : document;
    const auto doc = m_docs.value(actual);
    const auto baseline =
        QJsonDocument::fromJson((!doc.existed && !doc.valueBaseline.isEmpty()
                                     ? doc.valueBaseline
                                     : doc.original)
                                    .toUtf8())
            .object();
    if (document == "theme")
      return changeSetting(row, atPath(baseline, key, row["default"]));
    if (!atPath(baseline, key).isValid()) {
      const auto changed = erasePath(json(m_docs[actual]), key.split('.'));
      setText(actual, changed == baseline
                          ? (m_docs[actual].existed ? m_docs[actual].original
                                                    : QString("{}\n"))
                          : QString::fromUtf8(QJsonDocument(changed).toJson()));
      return true;
    }
    return changeSetting(row, atPath(baseline, key));
  }
  return false;
}
bool ConfigStore::resetPage(QString page, QString output, int panel, int item) {
  Edit edit(*this, "Reset " + page);
  if ((page == "panels" || page == "widgets") && !output.isEmpty()) {
    auto monitors = value("layout", "monitors").toMap();
    if (!monitors.contains(output) && monitors.contains("*")) {
      monitors[output] = monitors["*"];
      setValue("layout", "monitors", monitors);
    }
  }
  bool changed = false;
  for (const auto &entry : settingsIndex()) {
    const auto row = entry.toMap();
    if (row["page"].toString() != page || !row["default"].isValid() ||
        row["default"].isNull())
      continue;
    if (!output.isEmpty() &&
        (row["output"].toString() != output || row["panel"].toInt() != panel ||
         (item >= 0 && row["item"].toInt() != item)))
      continue;
    changed = changeSetting(row, row["default"]) || changed;
  }
  return changed;
}
QVariantList ConfigStore::pageChanges(QString page) const {
  QVariantList result;
  for (const auto &entry : settingsIndex()) {
    const auto row = entry.toMap();
    if (row["page"].toString() != page)
      continue;
    const auto document = row["document"].toString();
    if (settingModified(row["id"].toString()))
      result << row;
  }
  return result;
}

QVariantMap ConfigStore::readUiState() const {
  QFile file(QFileInfo(m_state).absolutePath() + "/settings-ui.json");
  return file.open(QIODevice::ReadOnly)
             ? QJsonDocument::fromJson(file.readAll()).object().toVariantMap()
             : QVariantMap{};
}
void ConfigStore::writeUiState(QVariantMap state) const {
  const auto path = QFileInfo(m_state).absolutePath();
  QDir().mkpath(path);
  QSaveFile file(path + "/settings-ui.json");
  if (file.open(QIODevice::WriteOnly)) {
    file.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    file.write(QJsonDocument::fromVariant(state).toJson());
    file.commit();
  }
}
QVariantList ConfigStore::searchHistory() const {
  return readUiState()["searchHistory"].toList();
}
void ConfigStore::rememberSearch(QString query) {
  query = query.trimmed().left(120);
  if (query.isEmpty())
    return;
  auto state = readUiState();
  auto history = state["searchHistory"].toList();
  for (int i = history.size() - 1; i >= 0; --i)
    if (history[i].toString().compare(query, Qt::CaseInsensitive) == 0)
      history.removeAt(i);
  history.prepend(query);
  while (history.size() > 12)
    history.removeLast();
  state["searchHistory"] = history;
  writeUiState(state);
}
void ConfigStore::clearSearchHistory() {
  auto state = readUiState();
  state.remove("searchHistory");
  writeUiState(state);
}
QVariantMap ConfigStore::navigationState() const {
  return readUiState()["location"].toMap();
}
void ConfigStore::rememberLocation(QString page, double position) {
  auto state = readUiState();
  state["location"] =
      QVariantMap{{"page", page}, {"position", std::max(0., position)}};
  writeUiState(state);
}
void ConfigStore::rememberAppliedChanges() {
  auto state = readUiState();
  auto recent = state["recentChanges"].toList();
  for (const auto &change : pendingChanges())
    recent.prepend(QVariantMap{
        {"label", change.toMap()["label"]},
        {"time", QDateTime::currentDateTime().toString(Qt::ISODate)}});
  while (recent.size() > 12)
    recent.removeLast();
  state["recentChanges"] = recent;
  writeUiState(state);
}
QVariantList ConfigStore::recentChanges() const {
  return readUiState()["recentChanges"].toList();
}
