#include "ConfigStore.h"
#include <QDateTime>
#include <QJsonArray>
#include <QJsonDocument>

void ConfigStore::beginEdit(QString label) {
  if (m_replaying)
    return;
  if (m_editDepth++ == 0) {
    m_before = m_docs;
    m_editLabel = label;
  }
}
void ConfigStore::endEdit() {
  if (m_replaying || m_editDepth <= 0 || --m_editDepth)
    return;
  bool different = m_before.size() != m_docs.size();
  for (auto it = m_docs.cbegin(); !different && it != m_docs.cend(); ++it)
    different =
        !m_before.contains(it.key()) || m_before[it.key()].draft != it->draft;
  if (different) {
    const auto now = QDateTime::currentMSecsSinceEpoch();
    if (!m_undo.isEmpty() && m_undo.last().label == m_editLabel &&
        now - m_undo.last().time < 450) {
      m_undo.last().after = m_docs;
      m_undo.last().time = now;
    } else {
      m_undo.append({m_before, m_docs, m_editLabel, now});
      if (m_undo.size() > 50)
        m_undo.removeFirst();
    }
    m_redo.clear();
    emit historyChanged();
  }
  m_before.clear();
}
void ConfigStore::clearHistory() {
  m_undo.clear();
  m_redo.clear();
  if (!m_editDepth)
    m_before.clear();
  emit historyChanged();
}
void ConfigStore::undo() {
  if (m_undo.isEmpty())
    return;
  if (displayPreview())
    revertDisplays();
  const auto entry = m_undo.takeLast();
  m_docs = entry.before;
  m_waveCacheValid = false;
  m_redo.append(entry);
  emit changed();
  emit historyChanged();
  report("Undid " + entry.label + ". Save changes to keep this draft.");
}
void ConfigStore::redo() {
  if (m_redo.isEmpty())
    return;
  const auto entry = m_redo.takeLast();
  m_docs = entry.after;
  m_waveCacheValid = false;
  m_undo.append(entry);
  emit changed();
  emit historyChanged();
  report("Redid " + entry.label + ". Save changes to apply it.");
}
QVariant ConfigStore::savedValue(QString id, QString key,
                                 QVariant fallback) const {
  const auto d = m_docs.value(id);
  QJsonValue current =
      QJsonDocument::fromJson((!d.existed && !d.valueBaseline.isEmpty()
                                   ? d.valueBaseline
                                   : d.original)
                                  .toUtf8())
          .object();
  for (const auto &part : key.split('.', Qt::SkipEmptyParts)) {
    if (current.isArray())
      current = current.toArray().at(part.toInt());
    else
      current = current.toObject().value(part);
  }
  return current.isUndefined() || current.isNull() ? fromUi(fallback)
                                                   : current.toVariant();
}
QVariantList ConfigStore::pendingChanges() const {
  QVariantList result;
  for (const auto &d : m_docs) {
    const auto before = d.existed ? d.original : QString("{}\n");
    if (before == d.draft)
      continue;
    result << QVariantMap{{"id", d.id},
                          {"label", d.label},
                          {"path", d.path},
                          {"before", d.original},
                          {"after", d.draft}};
  }
  return result;
}
