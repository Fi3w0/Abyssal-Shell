#include "ConfigStore.h"
#include "WaveSettings.h"
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSet>
#include <cmath>
#include <functional>

namespace {
struct Rule {
  int start = 0, end = 0;
  QString raw, token, reason;
  QVariantMap values;
  QStringList locked;
};
// Keep offsets and newlines intact. Strings and comments cannot introduce
// structural braces, even when an app title contains "} # rule {".
QString mask(const QString &source, bool strings = true) {
  QString out = source;
  QChar quote;
  bool escaped = false, comment = false;
  for (int i = 0; i < source.size(); ++i) {
    const auto ch = source[i];
    if (ch == '\n') {
      comment = false;
      continue;
    }
    if (comment) {
      out[i] = ' ';
      continue;
    }
    if (!quote.isNull()) {
      if (strings)
        out[i] = ' ';
      if (escaped)
        escaped = false;
      else if (ch == '\\')
        escaped = true;
      else if (ch == quote)
        quote = QChar();
    } else if (ch == '"' || ch == '\'') {
      quote = ch;
      if (strings)
        out[i] = ' ';
    } else if (ch == '#' && (i == 0 || source[i - 1].isSpace())) {
      comment = true;
      out[i] = ' ';
    }
  }
  return out;
}
QString unquote(QString value) {
  if (value.startsWith('"') && value.endsWith('"')) {
    value = value.mid(1, value.size() - 2);
    QString result;
    for (int i = 0; i < value.size(); ++i) {
      if (value[i] == '\\' && i + 1 < value.size() &&
          (value[i + 1] == '\\' || value[i + 1] == '"'))
        ++i;
      result += value[i];
    }
    return result;
  }
  return value;
}
QString quoted(QString value) {
  value.replace("\\", "\\\\");
  value.replace("\"", "\\\"");
  return '"' + value + '"';
}
QVariantMap field(const QVariantList &fields, const QString &key) {
  for (const auto &entry : fields)
    if (entry.toMap()["key"] == key)
      return entry.toMap();
  return {};
}
bool encode(const QVariantMap &spec, const QVariant &value, QString &out) {
  if (!value.isValid() || value.isNull()) {
    out.clear();
    return true;
  }
  const auto kind = spec["kind"].toString();
  if (kind == "bool") {
    if (value.metaType().id() != QMetaType::Bool)
      return false;
    out = value.toBool() ? "true" : "false";
  } else if (kind == "number" || kind == "real") {
    bool ok;
    const auto number = value.toDouble(&ok);
    if (!ok || !std::isfinite(number) || number < spec["min"].toDouble() ||
        number > spec["max"].toDouble() ||
        (kind == "number" && std::floor(number) != number))
      return false;
    out = QString::number(number, 'g', 12);
  } else {
    const auto text = value.toString();
    if (text.trimmed().isEmpty() || text.contains('\n') ||
        text.contains('\r') || text.contains(QChar::Null))
      return false;
    if (kind == "choice") {
      bool found = false;
      for (const auto &choice : spec["choices"].toList())
        found |= choice.toMap()["value"] == text;
      if (!found)
        return false;
      out = text;
    } else {
      const auto key = spec["key"].toString();
      if (key == "size" || key == "position") {
        auto match =
            QRegularExpression(key == "size" ? "^([1-9][0-9]*)x([1-9][0-9]*)$"
                                             : "^(-?[0-9]+)x(-?[0-9]+)$")
                .match(text);
        if (!match.hasMatch())
          return false;
        for (int part : {1, 2}) {
          bool ok;
          match.captured(part).toInt(&ok);
          if (!ok)
            return false;
        }
      }
      out = quoted(text);
    }
  }
  return true;
}
QList<Rule> rules(const QString &source, const QVariantList &fields) {
  QList<Rule> result;
  const auto structure = mask(source);
  int depth = 0, start = -1, open = -1;
  for (int i = 0; i < structure.size(); ++i) {
    if (structure[i] == '{') {
      if (depth == 0) {
        int lineStart = structure.lastIndexOf('\n', i) + 1;
        if (structure.mid(lineStart, i - lineStart).trimmed() == "rule") {
          start = lineStart;
          open = i;
        }
      }
      ++depth;
    } else if (structure[i] == '}') {
      if (depth > 0)
        --depth;
      if (depth != 0 || start < 0)
        continue;
      Rule rule;
      rule.start = start;
      rule.end = i + 1;
      rule.raw = source.mid(start, rule.end - start);
      rule.token =
          QString::number(start) + ":" +
          QString::fromLatin1(QCryptographicHash::hash(
                                  rule.raw.toUtf8(), QCryptographicHash::Sha256)
                                  .toHex());
      const auto rawLines = rule.raw.split('\n');
      if (rawLines.size() < 3 ||
          !mask(source.mid(open + 1, source.indexOf('\n', open) - open - 1))
               .trimmed()
               .isEmpty() ||
          !mask(rawLines.last()).trimmed().startsWith('}') ||
          rule.raw.contains("{{") || source.contains("[["))
        rule.reason = "This rule uses compact syntax or expressions. Edit its "
                      "source in Expert.";
      QSet<QString> seen;
      const auto scanned = WaveSettings::scan(rule.raw);
      for (const auto &entry : scanned.entries) {
        if (!entry.key.startsWith("rule."))
          continue;
        const auto key = entry.key.mid(5);
        if (key.contains('.'))
          continue;
        if (seen.contains(key))
          rule.reason =
              "This rule repeats a property. Edit its source in Expert.";
        seen.insert(key);
        const auto spec = field(fields, key);
        QVariant value;
        const auto kind = spec["kind"].toString();
        if (kind == "bool" && (entry.value == "true" || entry.value == "false"))
          value = entry.value == "true";
        else if (kind == "number" || kind == "real") {
          bool ok;
          const auto n = entry.value.toDouble(&ok);
          if (ok && std::isfinite(n))
            value = n;
        } else if (!kind.isEmpty() &&
                   (QRegularExpression(R"re(^"(?:\\.|[^"\\])*"$)re")
                        .match(entry.value)
                        .hasMatch() ||
                    !entry.value.contains(
                        QRegularExpression(R"re([${}@()"'])re"))))
          value = unquote(entry.value);
        QString encoded;
        if (spec.isEmpty() || !value.isValid() || !encode(spec, value, encoded))
          rule.locked << key;
        else
          rule.values[key] = value;
      }
      // A shorthand must never be added beside a more specific decoration
      // block.
      for (const auto &key : {"border", "shadow", "rounding"})
        if (scanned.closingLines.contains("rule." + QString(key)))
          rule.locked << key;
      result << rule;
      start = open = -1;
    }
  }
  return result;
}
bool validCriteria(const QString &raw, const QVariantList &fields,
                   QString &error) {
  bool criterion = false, workspaceMatch = false, placement = false;
  for (const auto &entry : WaveSettings::scan(raw).entries) {
    if (!entry.key.startsWith("rule."))
      continue;
    const auto key = entry.key.mid(5);
    const auto spec = field(fields, key);
    criterion |=
        spec["criterion"].toBool() ||
        QStringList{"app_id_regex",        "title_regex", "initial_class_regex",
                    "initial_title_regex", "tag",         "is_xwayland"}
            .contains(key);
    workspaceMatch |= key == "on_workspace";
    placement |=
        QStringList{"float",          "tile",       "pin",      "maximize",
                    "fullscreen",     "size",       "position", "workspace",
                    "output",         "pin_output", "no_focus", "pseudo_tile",
                    "persistent_size"}
            .contains(key);
  }
  if (!criterion)
    error = "Choose at least one condition for this rule.";
  else if (workspaceMatch && placement)
    error = "A current-workspace condition cannot be combined with opening "
            "placement.";
  return error.isEmpty();
}
QString updated(const Rule &rule, const QString &key, const QString &value) {
  auto lines = rule.raw.split('\n');
  for (const auto &entry : WaveSettings::scan(rule.raw).entries) {
    if (entry.key != "rule." + key)
      continue;
    auto &line = lines[entry.line];
    const auto clean = mask(line, false).trimmed();
    const int tailStart = line.indexOf(clean) + clean.size();
    const auto tail = line.mid(tailStart);
    if (value.isEmpty()) {
      if (!tail.trimmed().isEmpty())
        line =
            QString(line.size() - line.trimmed().size(), ' ') + tail.trimmed();
      else
        lines.removeAt(entry.line);
    } else
      line = line.left(line.indexOf('=') + 1) + " " + value + tail;
    return lines.join('\n');
  }
  if (!value.isEmpty())
    lines.insert(lines.size() - 1, "    " + key + " = " + value);
  return lines.join('\n');
}
QString includePath(const QString &from, QString path) {
  if (path.startsWith("~/"))
    path = QDir::homePath() + path.mid(1);
  return QDir::cleanPath(
      QDir::isRelativePath(path) ? QFileInfo(from).dir().filePath(path) : path);
}
} // namespace

QVariantList ConfigStore::windowRuleFields() const {
  QFile file(":/registry/rules.json");
  return file.open(QIODevice::ReadOnly)
             ? QJsonDocument::fromJson(file.readAll()).array().toVariantList()
             : QVariantList{};
}
QVariantList ConfigStore::windowRules() const {
  QVariantList result;
  QSet<QString> visiting;
  const auto fields = windowRuleFields();
  std::function<void(QString, int)> visit = [&](QString path, int depth) {
    if (depth > 12)
      return;
    QString id = "wave:" + path;
    if (!m_docs.contains(id)) {
      const auto canonical = QFileInfo(path).canonicalFilePath();
      for (const auto &doc : m_docs)
        if (!canonical.isEmpty() && doc.target == canonical) {
          id = doc.id;
          break;
        }
    }
    if (!m_docs.contains(id) || visiting.contains(id))
      return;
    visiting.insert(id);
    const auto &doc = m_docs[id];
    for (const auto &entry : WaveSettings::scan(doc.draft).entries)
      if (!entry.include.isEmpty())
        visit(includePath(path, entry.include), depth + 1);
    for (const auto &rule : rules(doc.draft, fields)) {
      QStringList effects;
      for (const auto &v : fields) {
        const auto f = v.toMap();
        if (!f["criterion"].toBool() &&
            rule.values.contains(f["key"].toString()))
          effects << f["title"].toString();
      }
      const auto title =
          rule.values
              .value("app_id", rule.values.value(
                                   "title", rule.values.value("initial_class",
                                                              "Window rule")))
              .toString();
      result << QVariantMap{
          {"document", id},
          {"token", rule.token},
          {"source", doc.path},
          {"line", doc.draft.left(rule.start).count('\n') + 1},
          {"order", result.size() + 1},
          {"title", title},
          {"summary",
           effects.isEmpty() ? "No changes set" : effects.join(", ")},
          {"values", rule.values},
          {"locked", rule.locked},
          {"raw", rule.raw},
          {"readOnly", doc.readOnly || !rule.reason.isEmpty()},
          {"reason", rule.reason}};
    }
    visiting.remove(id);
  };
  visit(m_home + "/tidewm/config.wave", 0);
  return result;
}
QVariantMap ConfigStore::setWindowRule(QString document, QString token,
                                       QString key, QVariant value) {
  value = fromUi(value);
  const auto spec = field(windowRuleFields(), key);
  QString encoded;
  if (!desktopEditable() || !m_docs.contains(document) ||
      m_docs[document].readOnly || spec.isEmpty() ||
      !encode(spec, value, encoded)) {
    report("This rule value is unavailable or outside its allowed range.");
    return {};
  }
  for (const auto &rule : rules(m_docs[document].draft, windowRuleFields())) {
    if (rule.token != token)
      continue;
    if (!rule.reason.isEmpty() || rule.locked.contains(key)) {
      report(
          "This property needs the Expert editor; its source was preserved.");
      return {};
    }
    const auto replacement = updated(rule, key, encoded);
    QString error;
    if (!validCriteria(replacement, windowRuleFields(), error)) {
      report(error);
      return {};
    }
    auto next = m_docs[document].draft;
    next.replace(rule.start, rule.end - rule.start, replacement);
    Edit edit(*this, "Change window rule");
    setText(document, next);
    for (const auto &entry : windowRules()) {
      const auto item = entry.toMap();
      if (item["document"] == document &&
          item["token"].toString().startsWith(QString::number(rule.start) +
                                              ":"))
        return item;
    }
  }
  report("The rule changed since it was selected. Select it again.");
  return {};
}
QVariantMap ConfigStore::addWindowRule(QVariantMap criteria) {
  criteria = fromUi(criteria).toMap();
  QString raw = "rule {\n";
  for (auto it = criteria.cbegin(); it != criteria.cend(); ++it) {
    const auto spec = field(windowRuleFields(), it.key());
    QString encoded;
    if (spec.isEmpty() || !spec["criterion"].toBool() ||
        !encode(spec, it.value(), encoded) || encoded.isEmpty()) {
      report("Choose a valid window condition.");
      return {};
    }
    raw += "    " + it.key() + " = " + encoded + "\n";
  }
  raw += "}";
  QString error;
  if (!desktopEditable() || !validCriteria(raw, windowRuleFields(), error)) {
    report(error.isEmpty() ? "Window rules need TideWM's wavefmt validator."
                           : error);
    return {};
  }
  const auto mainPath = m_home + "/tidewm/config.wave";
  const auto managedPath = m_home + "/tidewm/abyssal-window-rules.wave";
  const auto main = "wave:" + mainPath;
  auto managed = "wave:" + managedPath;
  const auto canonical = QFileInfo(managedPath).canonicalFilePath();
  for (const auto &doc : m_docs)
    if (!canonical.isEmpty() && doc.target == canonical) {
      managed = doc.id;
      break;
    }
  for (const auto &path : {mainPath, managedPath})
    if (QFileInfo::exists(path) &&
        (!QFileInfo(path).isReadable() ||
         QFileInfo(path).canonicalFilePath().isEmpty())) {
      report("The rule source cannot be read safely.");
      return {};
    }
  auto candidate = m_docs.contains(managed) ? m_docs[managed].draft
                   : QFileInfo::exists(managedPath)
                       ? read(managedPath)
                       : "# Window rules managed by Abyssal Settings.\n";
  if (!candidate.endsWith('\n'))
    candidate += '\n';
  const int newStart = candidate.size();
  candidate += raw + "\n";
  bool recognized = false;
  for (const auto &entry : rules(candidate, windowRuleFields()))
    if (entry.start == newStart && entry.reason.isEmpty())
      recognized = true;
  if (!recognized) {
    report("Fix the rule source in Expert before adding a rule.");
    return {};
  }
  if ((m_docs.contains(main) && m_docs[main].readOnly) ||
      (m_docs.contains(managed) && m_docs[managed].readOnly)) {
    report("The rule source is read only.");
    return {};
  }
  Edit edit(*this, "Add window rule");
  if (!m_docs.contains(main)) {
    load(main, "config.wave", mainPath);
    if (!m_docs[main].existed)
      m_docs[main].draft.clear();
  }
  if (!m_docs.contains(managed)) {
    load(managed, "abyssal-window-rules.wave", managedPath);
    if (!m_docs[managed].existed)
      m_docs[managed].draft = "# Window rules managed by Abyssal Settings.\n";
  }
  bool included = false;
  for (const auto &entry : WaveSettings::scan(m_docs[main].draft).entries)
    if (!entry.include.isEmpty()) {
      const auto path = includePath(mainPath, entry.include);
      if (path == managedPath ||
          (!canonical.isEmpty() &&
           QFileInfo(path).canonicalFilePath() == canonical))
        included = true;
    }
  if (!included) {
    auto text = m_docs[main].draft;
    if (!text.isEmpty() && !text.endsWith('\n'))
      text += '\n';
    setText(main, text + "include \"abyssal-window-rules.wave\"\n");
  }
  auto text = m_docs[managed].draft;
  if (!text.endsWith('\n'))
    text += '\n';
  const int start = text.size();
  setText(managed, text + raw + "\n");
  for (const auto &entry : windowRules()) {
    const auto item = entry.toMap();
    if (item["document"] == managed &&
        item["token"].toString().startsWith(QString::number(start) + ":"))
      return item;
  }
  return {};
}
bool ConfigStore::removeWindowRule(QString document, QString token) {
  if (!desktopEditable() || !m_docs.contains(document) ||
      m_docs[document].readOnly)
    return false;
  for (const auto &rule : rules(m_docs[document].draft, windowRuleFields())) {
    if (rule.token != token)
      continue;
    if (!rule.reason.isEmpty()) {
      report("Remove this rule in Expert so its expressions stay explicit.");
      return false;
    }
    auto next = m_docs[document].draft;
    next.remove(rule.start, rule.end - rule.start);
    Edit edit(*this, "Remove window rule");
    setText(document, next);
    return true;
  }
  report("The rule changed since it was selected. Select it again.");
  return false;
}
