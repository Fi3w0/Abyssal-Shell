#include "ConfigStore.h"
#include <algorithm>

QVariantMap ConfigStore::searchDocuments(QString query, int limit) const {
  QVariantList results;
  int total = 0;
  limit = std::clamp(limit, 1, 500);
  if (!query.trimmed().isEmpty()) {
    for (const auto &d : m_docs) {
      const auto add = [&](int line, int column, int offset, QString snippet) {
        ++total;
        if (results.size() < limit)
          results << QVariantMap{{"id", d.id}, {"label", d.label},
                                 {"path", d.path}, {"readOnly", d.readOnly},
                                 {"dirty", d.draft != (d.existed ? d.original : "{}\n")},
                                 {"line", line}, {"column", column},
                                 {"offset", offset}, {"length", query.size()},
                                 {"snippet", snippet}};
      };
      if ((d.label + " " + d.path).contains(query, Qt::CaseInsensitive))
        add(0, 0, 0, {});
      // TextEdit uses LF paragraphs and UTF-16 cursor offsets, like QString.
      QString text = d.draft;
      text.replace("\r\n", "\n");
      int start = 0, line = 1;
      while (start <= text.size()) {
        const int newline = text.indexOf('\n', start);
        const int end = newline < 0 ? text.size() : newline;
        const auto contents = text.mid(start, end - start);
        const int column = contents.indexOf(query, 0, Qt::CaseInsensitive);
        if (column >= 0) {
          const int from = std::max(0, column - 45);
          auto snippet = contents.mid(from, 180);
          if (from) snippet.prepend(QChar(0x2026));
          if (from + 180 < contents.size()) snippet.append(QChar(0x2026));
          add(line, column + 1, start + column, snippet);
        }
        if (newline < 0) break;
        start = newline + 1;
        ++line;
      }
    }
  }
  return {{"results", results}, {"total", total},
          {"truncated", total > results.size()}};
}
