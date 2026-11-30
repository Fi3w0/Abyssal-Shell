#include "ConfigStore.h"

namespace {
QString shellQuote(QString text) {
  return "'" + text.replace('\'', "'\\''") + "'";
}
QString scriptArgument(const QString &command) {
  // TideWM's spawn parser handles POSIX quotes; Wave only unescapes quotes
  // and backslashes. Bash ANSI-C quoting keeps multiline scripts on one Wave
  // line, then eval executes the decoded script as written by the user.
  QString escaped;
  for (const auto character : command) {
    switch (character.unicode()) {
    case '\\': escaped += "\\\\"; break;
    case '\'': escaped += "\\'"; break;
    case '\n': escaped += "\\n"; break;
    case '\r': escaped += "\\r"; break;
    case '\t': escaped += "\\t"; break;
    default: escaped += character;
    }
  }
  return "eval -- $'" + escaped + "'";
}
}

QString ConfigStore::shellShortcutAction(QString command) const {
  if (command.trimmed().isEmpty() || command.contains(QChar::Null)) return {};
  return "spawn:bash -c " + shellQuote(scriptArgument(command));
}

QString ConfigStore::shortcutShellCommand(QString action) const {
  const QString prefix = "spawn:bash -c ";
  if (!action.startsWith(prefix)) return {};
  auto argument = action.mid(prefix.size());
  if (!argument.startsWith('\'') || !argument.endsWith('\'')) return {};
  argument = argument.mid(1, argument.size() - 2).replace("'\\''", "'");
  const QString scriptPrefix = "eval -- $'";
  if (!argument.startsWith(scriptPrefix) || !argument.endsWith('\'')) return {};
  const auto escaped = argument.mid(scriptPrefix.size(), argument.size() - scriptPrefix.size() - 1);
  QString command;
  for (int i = 0; i < escaped.size(); ++i) {
    auto character = escaped[i];
    if (character == '\\') {
      if (++i == escaped.size()) return {};
      switch (escaped[i].unicode()) {
      case '\\': character = '\\'; break;
      case '\'': character = '\''; break;
      case 'n': character = '\n'; break;
      case 'r': character = '\r'; break;
      case 't': character = '\t'; break;
      default: return {};
      }
    }
    command += character;
  }
  return shellShortcutAction(command) == action ? command : QString();
}
