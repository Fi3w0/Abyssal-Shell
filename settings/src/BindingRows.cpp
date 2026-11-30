#include "ConfigStore.h"
#include "WaveSettings.h"
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSet>
#include <algorithm>
#include <functional>

QString ConfigStore::composeShortcut(QVariantList modifiers,
                                     QString key) const {
  key = key.trimmed();
  if (key.isEmpty() || key.contains(QRegularExpression("[\\s{}\"#+;]")))
    return {};
  const QMap<QString, QString> aliases{
      {"win", "Super"},   {"meta", "Super"},
      {"super", "Super"}, {"logo", "Super"},
      {"mod4", "Super"},  {"control", "Ctrl"},
      {"ctrl", "Ctrl"},   {"alt", "Alt"},
      {"shift", "Shift"}, {"altgr", "ISO_Level3_Shift"}};
  QSet<QString> chosen;
  for (const auto &modifier : modifiers) {
    const auto name = aliases.value(modifier.toString().toLower());
    if (name.isEmpty())
      return {};
    chosen.insert(name);
  }
  QStringList result;
  for (const auto &modifier :
       {"Super", "Ctrl", "Alt", "Shift", "ISO_Level3_Shift"})
    if (chosen.contains(modifier))
      result << modifier;
  const QMap<QString, QString> keyAliases{
      {"enter", "Return"}, {"esc", "Escape"}, {"space", "space"}};
  key = keyAliases.value(key.toLower(), key.size() == 1 ? key.toUpper() : key);
  result << key;
  return result.join('+');
}

QVariantList ConfigStore::bindings() const {
  QVariantList result;
  const QRegularExpression binding(
      R"re(^\s*bind\s+([^\s{]+)\s*\{\s*("(?:\\.|[^"\\])*"|.*?)\s*\}\s*(?:#.*)?$)re");
  const QRegularExpression mode(
      R"re(^\s*mode\s+(?:"([^"]+)"|([^\s{]+))\s*\{\s*(?:#.*)?$)re");
  const QRegularExpression strings(
      R"re("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')re");
  for (const auto &d : m_docs) {
    if (!d.id.startsWith("wave:"))
      continue;
    QList<QPair<int, QString>> modes;
    int depth = 0, line = 0;
    for (const auto &source : d.draft.split('\n')) {
      const auto m = binding.match(source);
      if (m.hasMatch() &&
          (depth == 0 || (!modes.isEmpty() && depth == modes.last().first))) {
        auto action = m.captured(2);
        if (action.startsWith('"') && action.endsWith('"')) {
          const auto array =
              QJsonDocument::fromJson(("[" + action + "]").toUtf8()).array();
          if (!array.isEmpty() && array.first().isString())
            action = array.first().toString();
          else {
            ++line;
            continue;
          }
        }
        result << QVariantMap{
            {"id", d.id},
            {"file", d.label},
            {"line", line},
            {"chord", m.captured(1)},
            {"action", action},
            {"scope", modes.isEmpty() ? QString() : modes.last().second},
            {"readOnly", d.readOnly}};
        ++line;
        continue;
      }
      const auto newMode = mode.match(source);
      auto code = source;
      code.replace(strings, "STRING");
      code = code.section('#', 0, 0);
      depth += code.count('{') - code.count('}');
      depth = std::max(0, depth);
      if (newMode.hasMatch())
        modes.append({depth, newMode.captured(1).isEmpty()
                                 ? newMode.captured(2)
                                 : newMode.captured(1)});
      while (!modes.isEmpty() && depth < modes.last().first)
        modes.removeLast();
      ++line;
    }
  }
  return result;
}

QVariantMap ConfigStore::shortcutConflict(QString chord, QString id,
                                          int line) const {
  if (chord.trimmed().isEmpty())
    return {};
  QMap<QString, QString> variables;
  QSet<QString> visited;
  std::function<void(QString)> readVariables = [&](QString id) {
    if (visited.contains(id) || !m_docs.contains(id))
      return;
    visited.insert(id);
    const auto &doc = m_docs[id];
    for (const auto &entry : WaveSettings::scan(doc.draft).entries)
      if (!entry.include.isEmpty()) {
        auto path = entry.include;
        if (path.startsWith("~/"))
          path = QDir::homePath() + path.mid(1);
        if (QDir::isRelativePath(path))
          path = QFileInfo(doc.path).dir().filePath(path);
        readVariables("wave:" + QDir::cleanPath(path));
      }
    const QRegularExpression declaration(
        R"re(^\s*@([A-Za-z_]\w*)\s*=\s*["']?([A-Za-z0-9_+$-]+)["']?\s*(?:#.*)?$)re");
    for (const auto &line : doc.draft.split('\n')) {
      const auto match = declaration.match(line);
      if (match.hasMatch())
        variables[match.captured(1)] = match.captured(2);
    }
  };
  readVariables("wave:" + m_home + "/tidewm/config.wave");
  auto canonical = [&](QString value) {
    const QRegularExpression reference(R"(\$([A-Za-z_]\w*))");
    for (int depth = 0; depth < 8; ++depth) {
      auto match = reference.match(value);
      if (!match.hasMatch())
        break;
      if (!variables.contains(match.captured(1)))
        break;
      value.replace(match.capturedStart(), match.capturedLength(),
                    variables[match.captured(1)]);
    }
    auto parts = value.split('+');
    if (parts.contains(QString()))
      return QString();
    const auto key = parts.takeLast().toLower();
    QStringList modifiers;
    for (auto part : parts) {
      part = part.toLower();
      if (part == "control")
        part = "ctrl";
      if (part == "meta" || part == "win" || part == "logo" || part == "mod4")
        part = "super";
      modifiers << part;
    }
    modifiers.removeDuplicates();
    modifiers.sort();
    const QMap<QString, QString> aliases{{"enter", "return"},
                                         {"esc", "escape"}};
    return (modifiers + QStringList{aliases.value(key, key)}).join('+');
  };
  const auto target = canonical(chord);
  if (target.isEmpty())
    return {{"reason", "Enter valid modifiers and one key name."}};
  QString scope;
  const auto rows = bindings();
  for (const auto &entry : rows) {
    const auto row = entry.toMap();
    if (row["id"].toString() == id && row["line"].toInt() == line)
      scope = row["scope"].toString();
  }
  for (const auto &entry : rows) {
    auto row = entry.toMap();
    if (row["id"].toString() == id && row["line"].toInt() == line)
      continue;
    if (row["scope"].toString() == scope &&
        canonical(row["chord"].toString()) == target) {
      row["reason"] =
          "Already assigned to " + row["action"].toString() + " in " +
          row["file"].toString() +
          (scope.isEmpty() ? " (base shortcuts)." : " (mode " + scope + ").");
      return row;
    }
  }
  return {};
}
bool ConfigStore::removeShortcut(QString id, int line) {
  Edit edit(*this, "Remove shortcut");
  for (const auto &entry : bindings()) {
    const auto row = entry.toMap();
    if (row["id"].toString() != id || row["line"].toInt() != line ||
        row["readOnly"].toBool())
      continue;
    auto lines = m_docs[id].draft.split('\n');
    lines.removeAt(line);
    setText(id, lines.join('\n'));
    return true;
  }
  report("This shortcut moved or is read only. Reload before removing it.");
  return false;
}
