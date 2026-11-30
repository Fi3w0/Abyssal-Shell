#include "ConfigStore.h"
#include "WaveSettings.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QSysInfo>
#include <algorithm>
#include <cmath>

namespace {
QByteArray run(QString program, QStringList arguments, bool *ok = nullptr) {
  QProcess process;
  process.start(program, arguments);
  const bool success = process.waitForFinished(2500) &&
                       process.exitStatus() == QProcess::NormalExit &&
                       process.exitCode() == 0;
  if (!success && process.state() != QProcess::NotRunning) {
    process.kill();
    process.waitForFinished(500);
  }
  if (ok)
    *ok = success;
  return success ? process.readAllStandardOutput() : QByteArray();
}
QString iniValue(const QString &source, const QString &section,
                 const QString &key) {
  bool inside = false;
  for (const auto &line : source.split('\n')) {
    const auto text = line.trimmed();
    if (text.startsWith('['))
      inside = text == "[" + section + "]";
    else if (inside && text.section('=', 0, 0).trimmed() == key &&
             text.contains('='))
      return text.mid(text.indexOf('=') + 1).trimmed();
  }
  return {};
}
QString iniSet(QString source, QString section, QString key, QString value) {
  if (source == "{}\n")
    source.clear();
  auto lines = source.split('\n');
  int start = -1, end = lines.size();
  for (int i = 0; i < lines.size(); ++i) {
    if (lines[i].trimmed() == "[" + section + "]") {
      start = i;
      continue;
    }
    if (start >= 0 && lines[i].trimmed().startsWith('[')) {
      end = i;
      break;
    }
  }
  if (start < 0) {
    if (value.isEmpty())
      return source;
    if (!source.endsWith('\n') && !source.isEmpty())
      source += '\n';
    return source + "[" + section + "]\n" + key + "=" + value + "\n";
  }
  bool found = false;
  for (int i = end - 1; i > start; --i)
    if (lines[i].contains('=') &&
        lines[i].section('=', 0, 0).trimmed() == key) {
      if (found || value.isEmpty())
        lines.removeAt(i);
      else {
        lines[i] = key + "=" + value;
        found = true;
      }
    }
  if (!found && !value.isEmpty())
    lines.insert(start + 1, key + "=" + value);
  return lines.join('\n');
}
const QList<QPair<QString, QStringList>> categories{
    {"Browser",
     {"x-scheme-handler/http", "x-scheme-handler/https", "text/html"}},
    {"File manager", {"inode/directory"}},
    {"Text editor", {"text/plain"}},
    {"Images", {"image/png", "image/jpeg", "image/webp"}},
    {"Video", {"video/mp4", "video/x-matroska"}},
    {"Music", {"audio/mpeg", "audio/flac"}},
    {"PDF", {"application/pdf"}},
    {"Email", {"x-scheme-handler/mailto"}}};
QString quoted(QString value) {
  return "\"" + value.replace('\\', "\\\\").replace('"', "\\\"") + "\"";
}
} // namespace

bool ConfigStore::editWaveValue(QString key, QString encoded) {
  if (!desktopEditable() ||
      key.contains(QRegularExpression("[^A-Za-z0-9_.]")) ||
      encoded.contains('\n'))
    return false;
  const auto path = m_home + "/tidewm/config.wave", main = "wave:" + path;
  const auto ownedPath = m_home + "/tidewm/abyssal-settings.wave",
             owned = "wave:" + ownedPath;
  if (!m_docs.contains(main)) {
    load(main, "config.wave", path);
    if (!m_docs[main].existed)
      m_docs[main].draft.clear();
  }
  const auto scan = WaveSettings::scan(m_docs[main].draft);
  const auto target =
      scan.closingLines.contains(key.section('.', 0, 0)) ? main : owned;
  if (!m_docs.contains(target)) {
    load(target, "abyssal-settings.wave", ownedPath);
    if (!m_docs[target].existed)
      m_docs[target].draft = "# Abyssal preferences\n";
  }
  if (m_docs[main].readOnly || m_docs[target].readOnly) {
    report("The TideWM configuration is read only.");
    return false;
  }
  if (target == owned &&
      !m_docs[main].draft.contains("include \"abyssal-settings.wave\""))
    setText(main, m_docs[main].draft +
                      (m_docs[main].draft.endsWith('\n') ? "" : "\n") +
                      "include \"abyssal-settings.wave\"\n");
  setText(target, WaveSettings::set(m_docs[target].draft, key, encoded));
  m_waveCacheValid = false;
  return true;
}
QVariantList ConfigStore::cursorThemes() const {
  QVariantList themes;
  QSet<QString> seen;
  QStringList paths{QDir::homePath() + "/.icons"};
  for (const auto &root :
       QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation))
    paths << root + "/icons";
  for (const auto &path : paths) {
    QDir dir(path);
    for (const auto &name : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
      if (seen.contains(name) ||
          !QFileInfo(dir.filePath(name + "/cursors")).isDir())
        continue;
      seen.insert(name);
      themes << QVariantMap{{"value", name}, {"label", name}};
    }
  }
  std::sort(themes.begin(), themes.end(), [](const auto &a, const auto &b) {
    return a.toMap()["label"].toString() < b.toMap()["label"].toString();
  });
  return themes;
}
bool ConfigStore::setCursor(QString theme, int size) {
  Edit edit(*this, "Change TideWM cursor");
  bool available = false;
  for (const auto &entry : cursorThemes())
    if (entry.toMap()["value"] == theme)
      available = true;
  if (!available || size < 16 || size > 96) {
    report("Choose an installed cursor theme and a size from 16 to 96.");
    return false;
  }
  return editWaveValue("env.XCURSOR_THEME", quoted(theme)) &&
         editWaveValue("env.XCURSOR_SIZE", quoted(QString::number(size)));
}

QVariantMap ConfigStore::soundState() const {
  bool ok = false;
  const auto info =
      QJsonDocument::fromJson(run("pactl", {"--format=json", "info"}, &ok))
          .object();
  if (!ok)
    return {{"available", false},
            {"reason",
             "A PulseAudio-compatible audio server and pactl are required."}};
  QVariantMap state{{"available", true},
                    {"output", info["default_sink_name"].toString()},
                    {"input", info["default_source_name"].toString()}};
  for (const auto &kind : {"sinks", "sources"}) {
    bool listed = false;
    const auto nodes =
        QJsonDocument::fromJson(
            run("pactl", {"--format=json", "list", kind}, &listed))
            .array();
    if (!listed)
      return {{"available", false},
              {"reason", "The audio server did not return its device list."}};
    QVariantList choices;
    for (const auto &entry : nodes) {
      const auto node = entry.toObject();
      const auto name = node["name"].toString();
      if (QString(kind) == "sources" && name.endsWith(".monitor"))
        continue;
      double volume = 0;
      const auto channels = node["volume"].toObject();
      for (const auto &channel : channels) {
        auto percent = channel.toObject()["value_percent"].toString();
        percent.remove('%');
        volume += percent.toDouble();
      }
      if (!channels.isEmpty())
        volume /= channels.size();
      const QVariantMap row{{"value", name},
                            {"label", node["description"].toString(name)},
                            {"volume", volume},
                            {"muted", node["mute"].toBool()}};
      choices << row;
      const auto prefix =
          QString(kind) == "sinks" ? QString("output") : QString("input");
      if (state[prefix].toString() == name) {
        state[prefix + "Volume"] = volume;
        state[prefix + "Muted"] = node["mute"].toBool();
      }
    }
    state[kind] = choices;
  }
  return state;
}
bool ConfigStore::validateSystemChanges(QString &error) const {
  if (!m_docs.contains("sound") ||
      m_docs["sound"].draft ==
          (m_docs["sound"].existed ? m_docs["sound"].original : "{}\n"))
    return true;
  const auto state = soundState();
  if (!state["available"].toBool()) {
    error = state["reason"].toString();
    return false;
  }
  const auto values = json(m_docs["sound"]);
  for (const auto &prefix : {"output", "input"}) {
    const QString key(prefix);
    if (values.contains(key)) {
      const auto choices =
          state[key == "output" ? "sinks" : "sources"].toList();
      bool exists = false;
      for (const auto &choice : choices)
        if (choice.toMap()["value"].toString() == values[key].toString())
          exists = true;
      if (!exists) {
        error = "The selected audio device is no longer available.";
        return false;
      }
    }
    if (values.contains(key + "Volume") &&
        (!values[key + "Volume"].isDouble() ||
         values[key + "Volume"].toDouble() < 0 ||
         values[key + "Volume"].toDouble() > 100)) {
      error = "Volume must be from 0 to 100 percent.";
      return false;
    }
    if (values.contains(key + "Muted") && !values[key + "Muted"].isBool()) {
      error = "Audio mute must be true or false.";
      return false;
    }
  }
  return true;
}
bool ConfigStore::applySystemChanges(QString &error) {
  if (!m_docs.contains("sound") ||
      m_docs["sound"].draft ==
          (m_docs["sound"].existed ? m_docs["sound"].original : "{}\n"))
    return true;
  const auto before = soundState();
  const auto values = json(m_docs["sound"]);
  QList<QStringList> rollback;
  auto apply = [&](QStringList args) {
    bool ok = false;
    run("pactl", args, &ok);
    return ok;
  };
  for (const auto &prefix : {QString("output"), QString("input")}) {
    const auto type = prefix == "output" ? QString("sink") : QString("source");
    const auto name = values.contains(prefix) ? values[prefix].toString()
                                              : before[prefix].toString();
    QVariantMap original;
    for (const auto &node :
         before[prefix == "output" ? "sinks" : "sources"].toList())
      if (node.toMap()["value"].toString() == name)
        original = node.toMap();
    if (name.isEmpty())
      continue;
    if (values.contains(prefix)) {
      rollback.prepend({"set-default-" + type, before[prefix].toString()});
      if (!apply({"set-default-" + type, name})) {
        error = "Could not set the default audio device.";
        break;
      }
    }
    if (values.contains(prefix + "Volume")) {
      rollback.prepend({"set-" + type + "-volume", name,
                        QString::number(original["volume"].toDouble()) + "%"});
      if (!apply(
              {"set-" + type + "-volume", name,
               QString::number(values[prefix + "Volume"].toDouble()) + "%"})) {
        error = "Could not change audio volume.";
        break;
      }
    }
    if (values.contains(prefix + "Muted")) {
      rollback.prepend({"set-" + type + "-mute", name,
                        original["muted"].toBool() ? "1" : "0"});
      if (!apply({"set-" + type + "-mute", name,
                  values[prefix + "Muted"].toBool() ? "1" : "0"})) {
        error = "Could not change audio mute.";
        break;
      }
    }
  }
  if (!error.isEmpty()) {
    bool restored = true;
    for (const auto &args : rollback)
      restored = apply(args) && restored;
    if (!restored)
      error += " Some audio settings could not be restored; refresh devices "
               "before retrying.";
    return false;
  }
  return true;
}

QVariantList ConfigStore::defaultApplications() const {
  QVariantList result;
  const auto apps = applications();
  for (const auto &category : categories) {
    const auto current =
        iniValue(m_docs.value("mimeapps").draft, "Default Applications",
                 category.second.first())
            .section(';', 0, 0);
    QVariantList candidates;
    for (const auto &app : apps) {
      const auto data = app.toMap();
      const auto types = data["mimeTypes"].toStringList();
      bool compatible = false;
      for (const auto &type : category.second)
        if (types.contains(type))
          compatible = true;
      if (compatible)
        candidates << QVariantMap{{"value", data["id"]},
                                  {"label", data["label"]}};
    }
    QString inherited;
    if (current.isEmpty())
      inherited = QString::fromUtf8(run("xdg-mime", {"query", "default",
                                                     category.second.first()}))
                      .trimmed();
    result << QVariantMap{{"id", category.first},
                          {"current", current},
                          {"inherited", inherited},
                          {"candidates", candidates}};
  }
  return result;
}
bool ConfigStore::setDefaultApplication(QString category, QString desktopId) {
  Edit edit(*this, "Change TideWM default application");
  if (!m_docs.contains("mimeapps"))
    return false;
  if (!desktopId.isEmpty()) {
    bool found = false;
    for (const auto &app : defaultApplications())
      if (app.toMap()["id"] == category)
        for (const auto &candidate : app.toMap()["candidates"].toList())
          if (candidate.toMap()["value"] == desktopId)
            found = true;
    if (!found) {
      report("Choose an installed application compatible with this file type.");
      return false;
    }
  }
  for (const auto &definition : categories)
    if (definition.first == category) {
      auto source = m_docs["mimeapps"].draft;
      for (const auto &type : definition.second)
        source = iniSet(source, "Default Applications", type,
                        desktopId.isEmpty() ? QString() : desktopId + ";");
      setText("mimeapps", source);
      return true;
    }
  return false;
}
QVariantMap ConfigStore::systemStatus() const {
  QVariantList backends;
  for (const auto &tool :
       {"wavefmt", "wlr-randr", "pactl", "gio", "xdg-mime", "fc-list"})
    backends << QVariantMap{
        {"name", tool},
        {"available", !QStandardPaths::findExecutable(tool).isEmpty() ||
                          (QString(tool) == "wavefmt" && desktopEditable())}};
  return {
      {"os", QSysInfo::prettyProductName()},
      {"kernel", QSysInfo::kernelVersion()},
      {"architecture", QSysInfo::currentCpuArchitecture()},
      {"backends", backends},
      {"tidewm", QString::fromUtf8(run("TideWM", {"--version"})).trimmed()}};
}
