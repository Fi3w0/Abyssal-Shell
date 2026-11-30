#pragma once
#include <QObject>
#include <QTemporaryDir>
class ConfigTest : public QObject {
  Q_OBJECT
  QTemporaryDir temp;
  QString root, config;
  void write(QString path, QByteArray data);
  QByteArray read(QString path);
private slots:
  void initTestCase();
  void init();
  void draftsDoNotWrite();
  void windowRulesPreserveSourcesAndRejectStaleEdits();
  void windowRulesDraftLifecycle();
  void windowRulesReuseIncludedSymlink();
  void historySearchAndSingleRevert();
  void wholeSetupPresetsAreAtomic();
  void scopedShortcutConflicts();
  void embeddedWidgetsPreserveUnknown();
  void displayTransactions();
  void systemSettingsAreScopedAndTransactional();
  void configSearchFindsDraftsAndIncludedFiles();
  void applyPreservesUnknownAndBacksUp();
  void malformedDraftIsBlocked();
  void externalChangesAreKept();
  void symlinksArePreserved();
  void changedSymlinkIsBlocked();
  void laterWriteFailureRollsBack();
  void shippedThemesCannotBeEdited();
  void keybindDuplicateIsBlocked();
  void bashShortcutsRoundTripAndPreserveComments();
  void autostartPreservesExistingStartup();
  void appLookUsesProtectedDrafts();
  void invalidAppLookIsBlocked();
  void resetAppLookPreservesUnknownKeys();
  void desktopReadsIncludesInOrder();
  void desktopDraftsPreserveAndApply();
  void desktopInvalidAndExternalChanges();
  void animationPresetsAndOverrides();
  void accentIsSharedAndShippedThemeIsKept();
  void externalChangesReloadWithoutLosingDrafts();
  void deviceSettingsCanBeRestored();
  void qmlObjectsAndArraysRemainStructured();
  void themePresetsRoundTrip();
  void panelPresetsRoundTrip();
  void invalidPresetsDoNotChangeDrafts();
};
