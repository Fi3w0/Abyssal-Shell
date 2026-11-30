#include "ConfigStore.h"
#include "WaveSettings.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <algorithm>
#include <cmath>

QVariantList ConfigStore::displayState() const {
  QProcess p;
  p.start("wlr-randr", {"--json"});
  if (!p.waitForFinished(2500) || p.exitCode())
    return {};
  return QJsonDocument::fromJson(p.readAllStandardOutput())
      .array()
      .toVariantList();
}
bool ConfigStore::runDisplayCommand(const QVariantList &outputs,
                                    QString &error) const {
  QStringList args;
  for (const auto &v : outputs) {
    const auto o = v.toMap(), pos = o.value("position").toMap();
    args << "--output" << o.value("name").toString() << "--pos"
         << QString::number(pos.value("x").toInt()) + "," +
                QString::number(pos.value("y").toInt())
         << "--scale" << QString::number(o.value("scale", 1).toDouble(), 'g', 8)
         << "--transform" << o.value("transform", "normal").toString();
  }
  QProcess p;
  p.start("wlr-randr", args);
  if (!p.waitForFinished(4000) || p.exitCode() ||
      p.exitStatus() != QProcess::NormalExit) {
    error = "Display transaction failed: " +
            QString::fromUtf8(p.readAllStandardError());
    return false;
  }
  return true;
}
bool ConfigStore::testDisplays(QVariantList candidate) {
  const auto live = displayState();
  if (live.isEmpty() || candidate.size() != live.size()) {
    report(
        "Display management is unavailable or outputs changed. Refresh first.");
    return false;
  }
  QSet<QString> names;
  const QStringList transforms{"normal",      "90",         "180",
                               "270",         "flipped",    "flipped-90",
                               "flipped-180", "flipped-270"};
  for (const auto &v : candidate) {
    const auto o = v.toMap();
    const auto name = o.value("name").toString();
    const auto found =
        std::find_if(live.begin(), live.end(), [&](const QVariant &x) {
          return x.toMap().value("name") == name;
        });
    const auto pos = o.value("position").toMap();
    const double scale = o.value("scale").toDouble();
    if (found == live.end() || names.contains(name) || !std::isfinite(scale) ||
        scale < .5 || scale > 4 ||
        !transforms.contains(o.value("transform").toString()) ||
        !pos.contains("x") || !pos.contains("y") ||
        std::abs(pos.value("x").toDouble()) > 32768 ||
        std::abs(pos.value("y").toDouble()) > 32768 ||
        o.value("enabled") != found->toMap().value("enabled") ||
        o.value("modes") != found->toMap().value("modes")) {
      report("Invalid display arrangement. This TideWM version supports "
             "position, scale and rotation for connected outputs.");
      return false;
    }
    names.insert(name);
  }
  QString error;
  if (!runDisplayCommand(candidate, error)) {
    report(error);
    return false;
  }
  if (m_displayBaseline.isEmpty())
    m_displayBaseline = live;
  m_displayCandidate = candidate;
  m_displayCountdown = 15;
  m_displayTimer.start();
  emit displayChanged();
  return true;
}
bool ConfigStore::persistDisplays(const QVariantList &outputs) {
  Edit edit(*this, "Display arrangement");
  const auto before = m_docs;
  const QRegularExpression header(
      R"re(^\s*output\s+(?:"([^"\n]+)"|([^\s{}]+))\s*\{\s*(?:#.*)?$)re");
  for (const auto &v : outputs) {
    const auto o = v.toMap(), pos = o.value("position").toMap();
    const auto name = o.value("name").toString();
    if (!QRegularExpression("^[A-Za-z0-9_.:-]+$").match(name).hasMatch()) {
      report("Unsupported output name.");
      m_docs = before;
      return false;
    }
    const QMap<QString, QString> values{
        {"position", QString::number(pos.value("x").toInt()) + "x" +
                         QString::number(pos.value("y").toInt())},
        {"scale", QString::number(o.value("scale").toDouble(), 'g', 8)},
        {"transform", o.value("transform").toString()}};
    bool matched = false;
    for (auto it = m_docs.begin(); it != m_docs.end(); ++it) {
      if (!it.key().startsWith("wave:"))
        continue;
      auto lines = it->draft.split('\n');
      for (int i = 0; i < lines.size(); ++i) {
        const auto h = header.match(lines[i]);
        if (!h.hasMatch() ||
            (h.captured(1).isEmpty() ? h.captured(2) : h.captured(1)) != name)
          continue;
        int end = i + 1;
        // Named output blocks only contain plain assignments. Refuse nested or
        // executable bodies rather than rewriting an opaque Wave expression.
        while (end < lines.size() && !QRegularExpression(R"(^\s*}\s*(?:#.*)?$)")
                                          .match(lines[end])
                                          .hasMatch()) {
          if (lines[end].contains('{') || lines[end].contains('}')) {
            report("Edit this output's custom block in Expert mode.");
            m_docs = before;
            return false;
          }
          ++end;
        }
        if (end == lines.size() || it->readOnly) {
          report("Output block is incomplete or read only.");
          m_docs = before;
          return false;
        }
        auto body = lines.mid(i + 1, end - i - 1).join('\n') + "\n";
        for (auto x = values.begin(); x != values.end(); ++x)
          body = WaveSettings::set(body, x.key(), x.value());
        lines.erase(lines.begin() + i + 1, lines.begin() + end);
        auto replacement = body.split('\n');
        if (!replacement.isEmpty() && replacement.last().isEmpty())
          replacement.removeLast();
        for (int n = 0; n < replacement.size(); ++n)
          lines.insert(i + 1 + n, (replacement[n].isEmpty() ||
                                           replacement[n].front().isSpace()
                                       ? replacement[n]
                                       : "    " + replacement[n]));
        i += replacement.size() + 1;
        matched = true;
      }
      it->draft = lines.join('\n');
    }
    if (!matched) {
      auto id = "wave:" + m_home + "/tidewm/config.wave";
      if (!m_docs.contains(id) || m_docs[id].readOnly) {
        report("No editable TideWM configuration.");
        m_docs = before;
        return false;
      }
      auto &d = m_docs[id];
      if (d.draft == "{}\n")
        d.draft.clear();
      d.draft += "\noutput " + name + " {\n";
      for (auto x = values.begin(); x != values.end(); ++x)
        d.draft += "    " + x.key() + " = " + x.value() + "\n";
      d.draft += "}\n";
    }
  }
  m_waveCacheValid = false;
  emit changed();
  return true;
}
bool ConfigStore::keepDisplays() {
  if (!m_displayCountdown || m_displayCandidate.isEmpty())
    return false;
  if (!persistDisplays(m_displayCandidate)) {
    revertDisplays();
    return false;
  }
  m_displayTimer.stop();
  m_displayCountdown = 0;
  emit displayChanged();
  report("Display arrangement added to draft. Save changes to keep it across "
         "sessions.");
  return true;
}
bool ConfigStore::revertDisplays() {
  if (m_displayBaseline.isEmpty())
    return true;
  QString error;
  if (!runDisplayCommand(m_displayBaseline, error)) {
    m_displayTimer.stop();
    m_displayCountdown = 0;
    report(error);
    emit displayChanged();
    return false;
  }
  m_displayTimer.stop();
  m_displayBaseline.clear();
  m_displayCandidate.clear();
  m_displayCountdown = 0;
  emit displayChanged();
  return true;
}
