#pragma once
#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QMap>
#include <QObject>
#include <QTimer>
#include <QVariant>
#include <QUrl>

class ConfigStore : public QObject {
  Q_OBJECT
  Q_PROPERTY(QVariantList documents READ documents NOTIFY changed)
  Q_PROPERTY(QVariantList themes READ themes NOTIFY changed)
  Q_PROPERTY(QVariantList panelPresets READ panelPresets NOTIFY changed)
  Q_PROPERTY(QVariantList bindings READ bindings NOTIFY changed)
  Q_PROPERTY(QVariantList windowRules READ windowRules NOTIFY changed)
  Q_PROPERTY(QVariantList windowRuleFields READ windowRuleFields CONSTANT)
  Q_PROPERTY(int dirtyCount READ dirtyCount NOTIFY changed)
  Q_PROPERTY(QString message READ message NOTIFY messageChanged)
  Q_PROPERTY(QString shellRoot READ shellRoot CONSTANT)
  Q_PROPERTY(QVariantList desktopPages READ desktopPages CONSTANT)
  Q_PROPERTY(bool desktopEditable READ desktopEditable CONSTANT)
  Q_PROPERTY(bool externalChange READ externalChange NOTIFY changed)
  Q_PROPERTY(bool canUndo READ canUndo NOTIFY historyChanged)
  Q_PROPERTY(bool canRedo READ canRedo NOTIFY historyChanged)
  Q_PROPERTY(QVariantList pendingChanges READ pendingChanges NOTIFY changed)
  Q_PROPERTY(QVariantList settingsIndex READ settingsIndex NOTIFY changed)
  Q_PROPERTY(QVariantList setupPresets READ setupPresets NOTIFY changed)
  Q_PROPERTY(int displayCountdown READ displayCountdown NOTIFY displayChanged)
  Q_PROPERTY(bool displayPreview READ displayPreview NOTIFY displayChanged)
public:
  explicit ConfigStore(QString root, QObject *parent = nullptr);
  QVariantList documents() const;
  QVariantList themes() const;
  QVariantList bindings() const;
  QVariantList windowRules() const;
  QVariantList windowRuleFields() const;
  Q_INVOKABLE QVariantMap addWindowRule(QVariantMap criteria);
  Q_INVOKABLE QVariantMap setWindowRule(QString document, QString token, QString key, QVariant value);
  Q_INVOKABLE bool removeWindowRule(QString document, QString token);
  int dirtyCount() const;
  QString message() const { return m_message; }
  QString shellRoot() const { return m_root; }
  bool externalChange() const { return m_externalChange; }
  Q_INVOKABLE QVariant value(QString id, QString key,
                             QVariant fallback = {}) const;
  Q_INVOKABLE void setValue(QString id, QString key, QVariant value);
  Q_INVOKABLE QString text(QString id) const;
  Q_INVOKABLE void setText(QString id, QString text);
  Q_INVOKABLE QVariantMap searchDocuments(QString query, int limit = 200) const;
  Q_INVOKABLE bool setBinding(QString id, int line, QString chord,
                              QString action);
  Q_INVOKABLE void setAutostart(QVariantList apps);
  Q_INVOKABLE QVariantMap account() const;
  Q_INVOKABLE QString copyTheme(QString id);
  QVariantList panelPresets() const;
  Q_INVOKABLE QString saveTheme(QString name);
  Q_INVOKABLE bool setThemeColor(QString key, QString color);
  Q_INVOKABLE bool setThemeOption(QString key, QVariant value);
  Q_INVOKABLE QString savePanelPreset(QString name);
  Q_INVOKABLE bool loadPanelPreset(QString id);
  Q_INVOKABLE QString importPreset(QString kind, QUrl file);
  Q_INVOKABLE bool exportPreset(QString kind, QString id, QUrl file);
  Q_INVOKABLE void resetAppLook();
  QVariantList desktopPages() const;
  bool desktopEditable() const;
  Q_INVOKABLE QVariant desktopValue(QString key, QVariant fallback = {}) const;
  Q_INVOKABLE QVariant savedDesktopValue(QString key, QVariant fallback = {}) const;
  Q_INVOKABLE bool settingModified(QString id) const;
  Q_INVOKABLE bool setDesktopValue(QString key, QVariant value);
  Q_INVOKABLE QUrl desktopImageUrl(QString key) const;
  Q_INVOKABLE QVariantList keyboardLayouts() const;
  Q_INVOKABLE bool setAccent(QString color);
  Q_INVOKABLE QVariantList applications() const;
  Q_INVOKABLE QString shortcutName(int key, int modifiers) const;
  Q_INVOKABLE bool addShortcut(QString chord, QString action);
  Q_INVOKABLE QString shellShortcutAction(QString command) const;
  Q_INVOKABLE QString shortcutShellCommand(QString action) const;
  Q_INVOKABLE bool apply();
  Q_INVOKABLE void reload();
  Q_INVOKABLE void launch(QString action);
  Q_INVOKABLE QStringList outputs() const;
  Q_INVOKABLE QVariantMap capabilities() const;
  Q_INVOKABLE QVariantMap transitions() const;
  bool canUndo() const { return !m_undo.isEmpty(); }
  bool canRedo() const { return !m_redo.isEmpty(); }
  Q_INVOKABLE void undo();
  Q_INVOKABLE void redo();
  Q_INVOKABLE void beginEdit(QString label);
  Q_INVOKABLE void endEdit();
  QVariantList pendingChanges() const;
  QVariantList settingsIndex() const;
  Q_INVOKABLE QVariantList findSettings(QString query) const;
  Q_INVOKABLE QVariant savedValue(QString id, QString key, QVariant fallback = {}) const;
  Q_INVOKABLE bool revertSetting(QString settingId);
  Q_INVOKABLE bool resetPage(QString page, QString output = {}, int panel = -1, int item = -1);
  Q_INVOKABLE QVariantList pageChanges(QString page) const;
  Q_INVOKABLE QVariantList searchHistory() const;
  Q_INVOKABLE void rememberSearch(QString query);
  Q_INVOKABLE void clearSearchHistory();
  Q_INVOKABLE QVariantMap navigationState() const;
  Q_INVOKABLE void rememberLocation(QString page, double position);
  Q_INVOKABLE QVariantList recentChanges() const;
  Q_INVOKABLE QVariantList widgetCatalog() const;
  Q_INVOKABLE QVariantList gpuChoices() const;
  Q_INVOKABLE bool editPanelItems(QString output, int panel, QVariantList items);
  Q_INVOKABLE QVariant savedPanelValue(QString output, int panel, QString key, QVariant fallback = {}) const;
  Q_INVOKABLE QVariantMap shortcutConflict(QString chord, QString id = {}, int line = -1) const;
  Q_INVOKABLE bool removeShortcut(QString id, int line);
  Q_INVOKABLE QString composeShortcut(QVariantList modifiers, QString key) const;
  QVariantList setupPresets() const;
  Q_INVOKABLE QString saveSetupPreset(QString name);
  Q_INVOKABLE QVariantList setupPresetChanges(QString id) const;
  Q_INVOKABLE bool loadSetupPreset(QString id);
  Q_INVOKABLE bool exportSetupPreset(QString id, QUrl path);
  Q_INVOKABLE QString importSetupPreset(QUrl path);
  Q_INVOKABLE QVariantList displayState() const;
  Q_INVOKABLE bool testDisplays(QVariantList outputs);
  Q_INVOKABLE bool keepDisplays();
  Q_INVOKABLE bool revertDisplays();
  int displayCountdown() const { return m_displayCountdown; }
  bool displayPreview() const { return !m_displayBaseline.isEmpty(); }
  Q_INVOKABLE QVariantList cursorThemes() const;
  Q_INVOKABLE bool setCursor(QString theme, int size);
  Q_INVOKABLE QVariantMap soundState() const;
  Q_INVOKABLE QVariantList defaultApplications() const;
  Q_INVOKABLE bool setDefaultApplication(QString category, QString desktopId);
  Q_INVOKABLE QVariantMap systemStatus() const;
  ~ConfigStore() override;

private:
  struct Document {
    QString id, label, path, target, original, draft, valueBaseline;
    bool existed = false, readOnly = false;
  };
  struct History { QMap<QString, Document> before, after; QString label; qint64 time = 0; };
  class Edit {
    ConfigStore &s;
  public:
    Edit(ConfigStore &store, QString label) : s(store) { s.beginEdit(label); }
    ~Edit() { s.endEdit(); }
  };
  QList<History> m_undo, m_redo;
  QMap<QString, Document> m_before;
  QString m_editLabel;
  int m_editDepth = 0;
  bool m_replaying = false;
  QTimer m_displayTimer;
  QVariantList m_displayBaseline, m_displayCandidate;
  int m_displayCountdown = 0;
  mutable QVariantList m_widgetCatalog;
  mutable bool m_widgetLoaded = false;
  mutable bool m_savedWaveCacheValid = false;
  mutable QMap<QString, QString> m_savedWaveValues;
  mutable bool m_indexValid = false;
  mutable QVariantList m_indexCache;
  QString m_root, m_home, m_state, m_message;
  QMap<QString, Document> m_docs;
  mutable bool m_waveCacheValid = false;
  mutable QMap<QString, QString> m_waveValues;
  QFileSystemWatcher m_watcher;
  QTimer m_externalTimer;
  bool m_externalChange = false;
  void load(QString id, QString label, QString path, bool readonly = false);
  void loadWave(QString path, int depth = 0);
  void report(QString message);
  bool validate(const Document &doc, QString &error) const;
  bool unchanged(const Document &doc) const;
  static QString read(QString path);
  static QJsonObject json(const Document &doc);
  static QString waveValidator();
  static QVariant fromUi(QVariant value);
  QString activeThemeId() const;
  QString editableTheme();
  QString createPreset(QString kind, QString name, QJsonObject data);
  static bool validTheme(const QJsonObject &data, QString &error);
  static bool validLayout(const QJsonObject &data, QString &error);
  static bool validSetup(const QJsonObject &data, QString &error);
  void clearHistory();
  bool changeSetting(const QVariantMap &spec, QVariant value);
  bool revertDesktopKey(QString key);
  bool editWaveValue(QString key, QString encoded);
  bool persistDisplays(const QVariantList &outputs);
  bool runDisplayCommand(const QVariantList &outputs, QString &error) const;
  bool validateSystemChanges(QString &error) const;
  bool applySystemChanges(QString &error);
  QVariantMap readUiState() const;
  void writeUiState(QVariantMap state) const;
  void rememberAppliedChanges();
signals:
  void changed();
  void messageChanged();
  void historyChanged();
  void displayChanged();
};
