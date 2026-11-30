#include "config_test.h"
#include "../src/ConfigStore.h"
#include <QDir>
#include <QFile>
#include <QJSEngine>
#include <QJsonDocument>
#include <QStandardPaths>
#include <QtTest>
void ConfigTest::write(QString path, QByteArray data) {
  QDir().mkpath(QFileInfo(path).absolutePath());
  QFile f(path);
  QVERIFY(f.open(QIODevice::WriteOnly));
  f.write(data);
}

QByteArray ConfigTest::read(QString path) {
  QFile f(path);
  if (!f.open(QIODevice::ReadOnly))
    return {};
  return f.readAll();
}

void ConfigTest::initTestCase() {
  root = temp.path() + "/shell";
  config = temp.path() + "/config";
  qputenv("XDG_CONFIG_HOME", config.toUtf8());
  qputenv("XDG_STATE_HOME", (temp.path() + "/state").toUtf8());
  qputenv("PATH",
          (QDir::homePath() + "/.local/bin:" + qEnvironmentVariable("PATH"))
              .toUtf8());
}

void ConfigTest::init() {
  QDir(config).removeRecursively();
  QDir(root).removeRecursively();
  write(config + "/abyssal/appearance.json",
        R"({"theme":"sample","custom":42})");
  write(root + "/themes/sample.json",
        R"({"name":"Sample","colors":{"base":"#100d18","accent":"#b8a0df"}})");
}

void ConfigTest::draftsDoNotWrite() {
  ConfigStore s(root);
  s.setValue("appearance", "mono", true);
  QCOMPARE(s.dirtyCount(), 1);
  QVERIFY(!read(config + "/abyssal/appearance.json").contains("mono"));
}

void ConfigTest::configSearchFindsDraftsAndIncludedFiles() {
  write(config + "/tidewm/config.wave", "include \"input.wave\"\n");
  write(config + "/tidewm/input.wave", "# keyboard\nrepeat_rate = 25\n");
  ConfigStore store(root);
  store.setText("appearance", "{\n  \"draftOnly\": \"\xF0\x9F\x8C\x8A repeat_rate\"\n}\n");
  const auto found = store.searchDocuments("REPEAT_RATE");
  const auto rows = found["results"].toList();
  QCOMPARE(rows.size(), 2);
  for (const auto &row : rows) {
    const auto hit = row.toMap();
    const auto text = store.text(hit["id"].toString());
    QCOMPARE(text.mid(hit["offset"].toInt(), hit["length"].toInt()), QString("repeat_rate"));
    QCOMPARE(hit["line"].toInt(), 2);
  }
  QVERIFY(!read(config + "/abyssal/appearance.json").contains("draftOnly"));
  const auto capped = store.searchDocuments("repeat_rate", 1);
  QCOMPARE(capped["total"].toInt(), 2);
  QCOMPARE(capped["results"].toList().size(), 1);
  QVERIFY(capped["truncated"].toBool());
  QVERIFY(store.searchDocuments("  ")["results"].toList().isEmpty());
  QVERIFY(store.searchDocuments("no-such-option")["results"].toList().isEmpty());
  QVERIFY(!store.searchDocuments("input.wave")["results"].toList().isEmpty());
  QVERIFY(!store.searchDocuments("Sample")["results"].toList().isEmpty());
}

void ConfigTest::applyPreservesUnknownAndBacksUp() {
  ConfigStore s(root);
  s.setValue("appearance", "mono", true);
  QVERIFY(s.apply());
  QCOMPARE(s.value("appearance", "custom").toInt(), 42);
  QCOMPARE(s.dirtyCount(), 0);
  QVERIFY(s.message().contains("Backup:"));
}

void ConfigTest::malformedDraftIsBlocked() {
  ConfigStore s(root);
  s.setText("appearance", "{");
  QVERIFY(!s.apply());
  QVERIFY(read(config + "/abyssal/appearance.json").contains("custom"));
}

void ConfigTest::externalChangesAreKept() {
  ConfigStore s(root);
  s.setValue("appearance", "mono", true);
  write(config + "/abyssal/appearance.json", R"({"external":true})");
  QVERIFY(!s.apply());
  QVERIFY(read(config + "/abyssal/appearance.json").contains("external"));
  QCOMPARE(s.dirtyCount(), 1);
}

void ConfigTest::symlinksArePreserved() {
  QString target = temp.path() + "/real.json";
  write(target, R"({"custom":42})");
  QFile::remove(config + "/abyssal/appearance.json");
  QVERIFY(QFile::link(target, config + "/abyssal/appearance.json"));
  ConfigStore s(root);
  s.setValue("appearance", "mono", true);
  QVERIFY(s.apply());
  QVERIFY(QFileInfo(config + "/abyssal/appearance.json").isSymLink());
  QVERIFY(read(target).contains("mono"));
}

void ConfigTest::changedSymlinkIsBlocked() {
  QString a = temp.path() + "/a.json", b = temp.path() + "/b.json",
          p = config + "/abyssal/appearance.json";
  write(a, "{}");
  write(b, "{}");
  QFile::remove(p);
  QFile::link(a, p);
  ConfigStore s(root);
  s.setValue("appearance", "mono", true);
  QFile::remove(p);
  QFile::link(b, p);
  QVERIFY(!s.apply());
  QCOMPARE(read(b), QByteArray("{}"));
}

void ConfigTest::laterWriteFailureRollsBack() {
  QByteArray original = read(config + "/abyssal/appearance.json");
  write(config + "/abyssal/themes", "blocked");
  ConfigStore s(root);
  s.copyTheme("sample");
  QVERIFY(!s.apply());
  QCOMPARE(read(config + "/abyssal/appearance.json"), original);
}

void ConfigTest::shippedThemesCannotBeEdited() {
  ConfigStore s(root);
  s.setText("theme:sample", "{}");
  QCOMPARE(s.dirtyCount(), 0);
}

void ConfigTest::keybindDuplicateIsBlocked() {
  write(config + "/tidewm/config.wave",
        "bind Super+A { close-window }\nbind Super+B { toggle-floating }\n");
  ConfigStore s(root);
  auto rows = s.bindings();
  QCOMPARE(rows.size(), 2);
  auto b = rows[1].toMap();
  QVERIFY(!s.setBinding(b["id"].toString(), b["line"].toInt(), "Super+A",
                        "toggle-floating"));
  QCOMPARE(s.dirtyCount(), 0);
}

void ConfigTest::bashShortcutsRoundTripAndPreserveComments() {
  const auto path = config + "/tidewm/config.wave";
  write(path, "# Existing keys\nbind Super+B { close-window } # keep this comment\n");
  ConfigStore store(root);
  const QString script = "value=\"O'Brien } # literal\"\nprintf '%s\\n' \"$value\" | cat\n# \\ $HOME \"quotes\"\n";
  const auto action = store.shellShortcutAction(script);
  QVERIFY(action.startsWith("spawn:bash -c "));
  QVERIFY(!action.contains('\n'));
  QCOMPARE(store.shortcutShellCommand(action), script);
  QVERIFY(store.shellShortcutAction(" \n ").isEmpty());
  QVERIFY(store.shellShortcutAction(QString("bad") + QChar::Null).isEmpty());
  QVERIFY(store.shortcutShellCommand("spawn:kitty").isEmpty());
  QVERIFY(store.shortcutShellCommand("spawn:bash -c 'echo unchanged'").isEmpty());
  QVERIFY(store.setBinding("wave:" + path, 1, "Super+B", action));
  QCOMPARE(store.bindings().size(), 1);
  QCOMPARE(store.bindings()[0].toMap()["action"].toString(), action);
  // Updating a script containing braces and hashes must not mistake its
  // contents for a Wave comment.
  QVERIFY(store.setBinding("wave:" + path, 1, "Super+B", action));
  QVERIFY(store.text("wave:" + path).contains("} # keep this comment"));
  QVERIFY(!read(path).contains("spawn:bash"));
  QVERIFY(store.addShortcut("Super+F8", store.shellShortcutAction("printf '%s' '$HOME'")));
  QVERIFY(!store.addShortcut("Super+B", action));
  if (!QStandardPaths::findExecutable("wavefmt").isEmpty()) {
    QVERIFY2(store.apply(), qPrintable(store.message()));
    store.reload();
    QCOMPARE(store.shortcutShellCommand(store.bindings()[0].toMap()["action"].toString()), script);
    QVERIFY(read(path).contains("# keep this comment"));
  }
}

void ConfigTest::autostartPreservesExistingStartup() {
  if (QStandardPaths::findExecutable("wavefmt").isEmpty())
    QSKIP("wavefmt unavailable");
  write(config + "/tidewm/config.wave", "spawn = [\"shell-start\"]\n");
  ConfigStore s(root);
  s.setAutostart({QVariantMap{{"name", "Music"},
                              {"command", "music app"},
                              {"enabled", true}},
                  QVariantMap{{"name", "Disabled"},
                              {"command", "do-not-run"},
                              {"enabled", false}}});
  QVERIFY(s.apply());
  QVERIFY(read(config + "/tidewm/config.wave").contains("shell-start"));
  QVERIFY(
      read(config + "/tidewm/config.wave").contains("abyssal-autostart.wave"));
  auto managed = read(config + "/tidewm/abyssal-autostart.wave");
  QVERIFY(managed.contains("music app"));
  QVERIFY(!managed.contains("do-not-run"));
}
void ConfigTest::appLookUsesProtectedDrafts() {
  ConfigStore s(root);
  s.setValue("settings", "backgroundStyle", "custom");
  s.setValue("settings", "backgroundTop", "#16305a");
  s.setValue("settings", "snow", 0);
  QVERIFY(!QFileInfo::exists(config + "/abyssal/settings.json"));
  QVERIFY(s.apply());
  s.reload();
  QCOMPARE(s.value("settings", "snow").toInt(), 0);
  QCOMPARE(s.value("settings", "backgroundTop").toString(), "#16305a");
  s.setValue("settings", "snow", 80);
  write(config + "/abyssal/settings.json", R"({"external":true})");
  QVERIFY(!s.apply());
  QVERIFY(read(config + "/abyssal/settings.json").contains("external"));
}

void ConfigTest::invalidAppLookIsBlocked() {
  for (const auto &draft :
       {R"({"glass":16})", R"({"snow":-1})", R"({"windowOpacity":39})",
        R"({"glowStrength":41})", R"({"backgroundTop":"broken"})",
        R"({"backgroundStyle":"broken"})", R"({"density":"broken"})",
        R"({"drift":1})"}) {
    ConfigStore s(root);
    s.setText("settings", draft);
    QVERIFY(!s.apply());
    QVERIFY(!QFileInfo::exists(config + "/abyssal/settings.json"));
  }
}

void ConfigTest::resetAppLookPreservesUnknownKeys() {
  write(config + "/abyssal/settings.json", R"({"glass":10,"future":42})");
  ConfigStore s(root);
  s.resetAppLook();
  QCOMPARE(s.value("settings", "glass", 3).toInt(), 3);
  QCOMPARE(s.value("settings", "future").toInt(), 42);
  QVERIFY(read(config + "/abyssal/settings.json").contains("glass"));
  QVERIFY(s.apply());
  QVERIFY(!read(config + "/abyssal/settings.json").contains("glass"));
  s.setText("settings", "{broken");
  s.resetAppLook();
  QCOMPARE(s.text("settings"), "{broken");
}

void ConfigTest::desktopReadsIncludesInOrder() {
  write(config + "/tidewm/config.wave",
        "gaps = 4\ninclude \"look.wave\"\ngaps = 9\n");
  write(config + "/tidewm/look.wave",
        "gaps = 6\nscroll {\n tile_proportion = 0.94\n center_focused = "
        "true\n}\nrule {\n gaps = 55\n}\nbind Super+Q { close-window }\n");
  ConfigStore s(root);
  QCOMPARE(s.desktopValue("gaps").toInt(), 9);
  QCOMPARE(s.desktopValue("scroll.tile_proportion").toDouble(), .94);
  QCOMPARE(s.desktopValue("scroll.center_focused").toString(), "always");
  write(config + "/tidewm/config.wave", "gaps = 4\ninclude \"look.wave\"\n");
  s.reload();
  QCOMPARE(s.desktopValue("gaps").toInt(), 4);
  QCOMPARE(s.dirtyCount(), 0);
}
void ConfigTest::desktopDraftsPreserveAndApply() {
  if (!ConfigStore(root).desktopEditable())
    QSKIP("wavefmt unavailable");
  const QByteArray original = "# My configuration\ngaps = 9\ninclude "
                              "\"look.wave\"\nbind Super+Q { close-window }\n";
  write(config + "/tidewm/config.wave", original);
  write(config + "/tidewm/look.wave", "rounding {\n radius = 12\n}\n");
  ConfigStore s(root);
  QVERIFY(s.setDesktopValue("engine", "scroll"));
  QVERIFY(s.setDesktopValue("gaps", 18));
  QVERIFY(s.setDesktopValue("scroll.tile_proportion", .67));
  QVERIFY(
      s.setDesktopValue("scroll.preset_widths", QVariantList{.333, .5, .8}));
  QVERIFY(s.setDesktopValue("input.touchpad.natural_scroll", true));
  QCOMPARE(read(config + "/tidewm/config.wave"), original);
  QVERIFY(!QFileInfo::exists(config + "/tidewm/abyssal-settings.wave"));
  QCOMPARE(s.desktopValue("gaps").toInt(), 18);
  QVERIFY(s.apply());
  QVERIFY(read(config + "/tidewm/config.wave").contains("# My configuration"));
  QVERIFY(read(config + "/tidewm/config.wave").contains("gaps = 18"));
  QVERIFY(read(config + "/tidewm/config.wave")
              .contains("bind Super+Q { close-window }"));
  QCOMPARE(read(config + "/tidewm/look.wave"),
           QByteArray("rounding {\n radius = 12\n}\n"));
  s.reload();
  QCOMPARE(s.desktopValue("engine").toString(), "scroll");
  QCOMPARE(s.desktopValue("scroll.tile_proportion").toDouble(), .67);
  QCOMPARE(s.desktopValue("input.touchpad.natural_scroll").toBool(), true);
  const auto managed = read(config + "/tidewm/abyssal-settings.wave");
  QVERIFY(s.setDesktopValue("gaps", 22));
  QVERIFY(s.setDesktopValue("gaps", 18));
  QCOMPARE(s.text("wave:" + config + "/tidewm/abyssal-settings.wave").toUtf8(),
           managed);
  QCOMPARE(s.dirtyCount(), 0);
}
void ConfigTest::desktopInvalidAndExternalChanges() {
  if (!ConfigStore(root).desktopEditable())
    QSKIP("wavefmt unavailable");
  write(config + "/tidewm/config.wave", "gaps = 8\n");
  ConfigStore s(root);
  QVERIFY(!s.setDesktopValue("gaps", -1));
  QVERIFY(!s.setDesktopValue("engine", "scroll\nspawn = malicious"));
  QVERIFY(!s.setDesktopValue("input.xkb_layout", "us\"\nspawn = malicious"));
  QVERIFY(!s.setDesktopValue("scroll.preset_widths", QVariantList{.5, .333}));
  QCOMPARE(s.dirtyCount(), 0);
  QVERIFY(s.setDesktopValue("gaps", 10));
  write(config + "/tidewm/config.wave", "# changed elsewhere\ngaps = 30\n");
  QVERIFY(!s.apply());
  QVERIFY(read(config + "/tidewm/config.wave").contains("gaps = 30"));
  QVERIFY(!QFileInfo::exists(config + "/tidewm/abyssal-settings.wave"));
  write(config + "/tidewm/config.wave", "include \"abyssal-settings.wave\"\n");
  write(config + "/tidewm/abyssal-settings.wave", "border {\n width = 2\n}\n");
  s.reload();
  QVERIFY(s.setDesktopValue("border.width", 3));
  write(config + "/tidewm/config.wave",
        "include \"abyssal-settings.wave\"\nborder {\n width = 8\n}\n");
  QVERIFY(!s.apply());
  QVERIFY(read(config + "/tidewm/abyssal-settings.wave").contains("width = 2"));
}
void ConfigTest::animationPresetsAndOverrides() {
  if (!ConfigStore(root).desktopEditable())
    QSKIP("wavefmt unavailable");
  write(config + "/tidewm/config.wave",
        "animations {\n open {\n  duration = 2s\n }\n preset = snappy\n}\n");
  ConfigStore s(root);
  QCOMPARE(s.desktopValue("animations.open.duration").toInt(), 2000);
  QCOMPARE(s.desktopValue("animations.close.duration").toInt(), 100);
  QVERIFY(s.setDesktopValue("animations.preset", "silk"));
  QCOMPARE(s.desktopValue("animations.open.duration").toInt(), 170);
  QVERIFY(s.setDesktopValue("animations.open.duration", 250));
  QCOMPARE(s.desktopValue("animations.open.duration").toInt(), 250);
  QVERIFY(s.setDesktopValue("animations.preset", "minimal"));
  QCOMPARE(s.desktopValue("animations.open.duration").toInt(), 100);
  QVERIFY(s.apply());
  write(config + "/tidewm/config.wave",
        "animations {\n open {\n duration = 500ms\n }\n}\nanimations {\n "
        "preset = snappy\n}\n");
  s.reload();
  QCOMPARE(s.desktopValue("animations.open.duration").toInt(), 120);
  QVERIFY(s.setDesktopValue("animations.open.duration", 280));
  QCOMPARE(s.desktopValue("animations.open.duration").toInt(), 280);
  QVERIFY(s.apply());
}
void ConfigTest::accentIsSharedAndShippedThemeIsKept() {
  ConfigStore s(root);
  const auto original = read(root + "/themes/sample.json");
  QVERIFY(s.setAccent("#123abc"));
  const auto id = s.value("appearance", "theme").toString();
  QVERIFY(id.startsWith("custom-"));
  QCOMPARE(s.value("theme:" + id, "colors.accent").toString(), "#123abc");
  QCOMPARE(s.value("theme:" + id, "tidewm.border").toList(),
           QVariantList({"#123abc", "#123abc"}));
  QCOMPARE(read(root + "/themes/sample.json"), original);
  QVERIFY(!s.setAccent("not a colour"));
}
void ConfigTest::externalChangesReloadWithoutLosingDrafts() {
  ConfigStore s(root);
  write(config + "/abyssal/appearance.json",
        R"({"theme":"external","custom":42})");
  QTRY_COMPARE(s.value("appearance", "theme").toString(), "external");
  QCOMPARE(s.dirtyCount(), 0);
  s.setValue("appearance", "theme", "my-draft");
  write(config + "/abyssal/appearance.json", R"({"theme":"other-app"})");
  QTRY_VERIFY(s.externalChange());
  QCOMPARE(s.value("appearance", "theme").toString(), "my-draft");
  QVERIFY(!s.apply());
  QVERIFY(read(config + "/abyssal/appearance.json").contains("other-app"));
}

void ConfigTest::deviceSettingsCanBeRestored() {
  if (!ConfigStore(root).desktopEditable())
    QSKIP("wavefmt unavailable");
  write(config + "/tidewm/config.wave",
        "input {\n xkb_layout = us\n touchpad {\n  tap_to_click = false # "
        "device preference\n }\n}\n");
  ConfigStore s(root);
  QVERIFY(s.setDesktopValue("input.touchpad.tap_to_click", true));
  QVERIFY(s.setDesktopValue("input.touchpad.natural_scroll", true));
  QCOMPARE(s.desktopValue("input.touchpad.tap_to_click").toBool(), true);
  QVERIFY(s.apply());
  s.reload();
  QVERIFY(s.setDesktopValue("input.touchpad.tap_to_click", "device-default"));
  QVERIFY(s.setDesktopValue("input.touchpad.natural_scroll", "device-default"));
  QCOMPARE(s.desktopValue("input.touchpad.tap_to_click").toBool(), false);
  QVERIFY(!s.desktopValue("input.touchpad.natural_scroll").isValid());
  QVERIFY(s.apply());
  QVERIFY(read(config + "/tidewm/config.wave")
              .contains("tap_to_click = false # device preference"));
  QVERIFY(!read(config + "/tidewm/config.wave").contains("natural_scroll"));
}
void ConfigTest::qmlObjectsAndArraysRemainStructured() {
  ConfigStore s(root);
  QJSEngine js;
  s.setValue(
      "layout", "monitors",
      QVariant::fromValue(js.evaluate("({'Display.with.dots':{panels:[{items:[{"
                                      "id:'clock',date:true}]}]}})")));
  auto monitors = s.value("layout", "monitors").toMap();
  const auto items = monitors["Display.with.dots"]
                         .toMap()["panels"]
                         .toList()[0]
                         .toMap()["items"]
                         .toList();
  QCOMPARE(items[0].toMap()["date"].toBool(), true);
  QVERIFY(!s.text("layout").contains("null"));
  if (s.desktopEditable()) {
    QVERIFY(
        s.setDesktopValue("scroll.preset_widths",
                          QVariant::fromValue(js.evaluate("[0.25,0.5,0.75]"))));
    QCOMPARE(s.desktopValue("scroll.preset_widths").toList().size(), 3);
  }
  s.setAutostart({QVariant::fromValue(
      js.evaluate("({name:'Music',command:'music-app',enabled:true})"))});
  QCOMPARE(s.value("autostart", "apps").toList()[0].toMap()["name"].toString(),
           "Music");
}
QTEST_GUILESS_MAIN(ConfigTest)

void ConfigTest::themePresetsRoundTrip() {
  ConfigStore s(root);
  const auto shipped = read(root + "/themes/sample.json");
  QVERIFY(s.setThemeColor("base", "#123456"));
  const auto editable = s.value("appearance", "theme").toString();
  QVERIFY(editable != "sample");
  QCOMPARE(s.value("theme:" + editable, "colors.base").toString(), "#123456");
  QVERIFY(s.setThemeColor("accent", "#abc123"));
  QVERIFY(s.setThemeOption("glass", .5));
  const auto saved = s.saveTheme("My ocean / test");
  QVERIFY(!saved.isEmpty());
  QVERIFY(!saved.contains('/'));
  QCOMPARE(s.value("theme:" + saved, "glass").toDouble(), .5);
  QVERIFY(!QFileInfo::exists(config + "/abyssal/themes/" + saved + ".json"));
  const auto output = QUrl::fromLocalFile(temp.path() + "/theme-export.json");
  QVERIFY(s.exportPreset("theme", "", output));
  QCOMPARE(read(root + "/themes/sample.json"), shipped);
  const auto imported = s.importPreset("theme", output);
  QVERIFY(!imported.isEmpty());
  QVERIFY(imported != saved);
  QCOMPARE(s.value("appearance", "theme").toString(), imported);
  QCOMPARE(s.value("theme:" + imported, "colors.base").toString(), "#123456");
  QCOMPARE(s.value("theme:" + imported, "tidewm.border").toList(),
           QVariantList({"#abc123", "#abc123"}));
  QVERIFY(s.apply());
  ConfigStore reopened(root);
  QCOMPARE(reopened.value("appearance", "theme").toString(), imported);
  QCOMPARE(reopened.value("theme:" + imported, "name").toString(), "My ocean / test");
  QCOMPARE(reopened.value("theme:" + imported, "glass").toDouble(), .5);
  QCOMPARE(read(root + "/themes/sample.json"), shipped);
}

void ConfigTest::panelPresetsRoundTrip() {
  const QByteArray layout = R"({"version":2,"future":{"keep":true},"monitors":{"DP-1.2":{"panels":[{"edge":"bottom","size":44,"items":[{"id":"clock","date":true},"tray"],"future":42}]},"*":{"panels":[]}}})";
  write(config + "/abyssal/layout.json", layout);
  ConfigStore s(root);
  const auto saved = s.savePanelPreset("Work / wide");
  QVERIFY(!saved.isEmpty());
  QCOMPARE(s.panelPresets().size(), 1);
  QVERIFY(!QFileInfo::exists(config + "/abyssal/panel-presets/" + saved + ".json"));
  s.setValue("layout", "monitors", QVariantMap{});
  QVERIFY(s.loadPanelPreset(saved));
  QCOMPARE(QJsonDocument::fromJson(s.text("layout").toUtf8()), QJsonDocument::fromJson(layout));
  const auto output = QUrl::fromLocalFile(temp.path() + "/panels-export.json");
  QVERIFY(s.exportPreset("panels", "", output));
  const auto imported = s.importPreset("panels", output);
  QVERIFY(!imported.isEmpty());
  QCOMPARE(s.panelPresets().size(), 2);
  s.setValue("layout", "monitors", QVariantMap{});
  QVERIFY(s.loadPanelPreset(imported));
  QCOMPARE(QJsonDocument::fromJson(s.text("layout").toUtf8()), QJsonDocument::fromJson(layout));
  QVERIFY(s.apply());
  ConfigStore reopened(root);
  QCOMPARE(reopened.panelPresets().size(), 2);
  QVERIFY(reopened.loadPanelPreset(saved));
  QCOMPARE(QJsonDocument::fromJson(reopened.text("layout").toUtf8()), QJsonDocument::fromJson(layout));
}

void ConfigTest::invalidPresetsDoNotChangeDrafts() {
  ConfigStore s(root);
  const auto before = s.dirtyCount();
  const auto selected = s.value("appearance", "theme");
  const auto file = temp.path() + "/invalid-preset.json";
  for (const auto &content : {QByteArray("{bad"), QByteArray("[]"), QByteArray(R"({"colors":{"base":"oops"}})"),
      QByteArray(R"({"colors":{"base":"#123456"},"glass":4})"),
      QByteArray(R"({"name":"bad\nname","colors":{"base":"#123456"}})"),
      QByteArray(R"({"colors":{"base":"#123456"},"tidewm":{"border":["#123456","bad"]}})"),
      QByteArray(R"({"format":"abyssal-panels","version":1,"layout":{"version":2,"monitors":{"*":{"panels":[{"items":[4]}]}}}})")}) {
    write(file, content);
    QVERIFY(s.importPreset("theme", QUrl::fromLocalFile(file)).isEmpty());
    QVERIFY(s.importPreset("panels", QUrl::fromLocalFile(file)).isEmpty());
    QCOMPARE(s.dirtyCount(), before);
    QCOMPARE(s.value("appearance", "theme"), selected);
  }
  QVERIFY(!s.setThemeColor("accent", "#80123456"));
  QVERIFY(!s.setThemeColor("not-a-role", "#123456"));
  QVERIFY(s.saveTheme("  ").isEmpty());
  QVERIFY(!s.loadPanelPreset("../../other"));
  QCOMPARE(s.dirtyCount(), before);
  const auto target = temp.path() + "/kept-export.json";
  const auto link = temp.path() + "/export-link.json";
  write(target, "keep me");
  QVERIFY(QFile::link(target, link));
  QVERIFY(!s.exportPreset("theme", "", QUrl::fromLocalFile(link)));
  QCOMPARE(read(target), QByteArray("keep me"));
  const auto editable = s.copyTheme("sample");
  s.setText("theme:" + editable, R"({"colors":{"base":"invalid"}})");
  QVERIFY(!s.exportPreset("theme", editable, QUrl::fromLocalFile(target)));
  QCOMPARE(read(target), QByteArray("keep me"));
}


void ConfigTest::historySearchAndSingleRevert() {
  write(config + "/abyssal/notifications.json", R"({"maxToasts":3,"extra":"keep"})");
  ConfigStore s(root);
  s.beginEdit("Two related changes");
  s.setValue("notifications", "maxToasts", 7);
  s.setValue("notifications", "dnd", true);
  s.endEdit();
  QVERIFY(s.canUndo()); QCOMPARE(s.pendingChanges().size(), 1);
  QVERIFY(s.settingModified("notifications.maxToasts"));
  QVERIFY(!s.findSettings("padding").isEmpty());
  QVERIFY(!s.findSettings("microphone").isEmpty());
  s.undo(); QCOMPARE(s.dirtyCount(), 0); QVERIFY(s.canRedo());
  s.redo(); QCOMPARE(s.value("notifications", "maxToasts").toInt(), 7);
  QVERIFY(s.revertSetting("notifications.maxToasts"));
  QCOMPARE(s.value("notifications", "maxToasts").toInt(), 3);
  QVERIFY(s.value("notifications", "dnd").toBool());
  QVERIFY(s.revertSetting("notifications.dnd")); QCOMPARE(s.dirtyCount(), 0);
  QVERIFY(s.resetPage("notifications"));
  QCOMPARE(s.value("notifications", "maxToasts").toInt(), 5);
  QCOMPARE(s.value("notifications", "extra").toString(), "keep");
  s.undo(); QCOMPARE(s.dirtyCount(), 0);
  QVERIFY(!read(config + "/abyssal/notifications.json").contains("dnd"));
  QVERIFY(s.setThemeColor("base", "#123456"));
  QVERIFY(s.settingModified("theme.colors.base"));
  QVERIFY(s.revertSetting("theme.colors.base"));
  QVERIFY(!s.settingModified("theme.colors.base"));
  s.rememberSearch("gaps"); s.rememberSearch("volume"); s.rememberSearch("GAPS");
  QCOMPARE(s.searchHistory().first().toString(), "GAPS");
  s.rememberLocation("keyboard", 250); QCOMPARE(s.navigationState()["position"].toDouble(), 250.);
}
void ConfigTest::wholeSetupPresetsAreAtomic() {
  write(config + "/tidewm/config.wave", "engine = classic\ngaps = 8\n");
  ConfigStore s(root);
  if (!s.desktopEditable()) QSKIP("wavefmt unavailable");
  const auto id = s.saveSetupPreset("My setup"); QVERIFY2(!id.isEmpty(), qPrintable(s.message()));
  const auto exported = temp.path() + "/whole-setup.json";
  QVERIFY(s.exportSetupPreset(id, QUrl::fromLocalFile(exported)));
  s.setValue("notifications", "maxToasts", 8);
  QVERIFY(s.setDesktopValue("gaps", 17));
  const auto before = s.text("notifications");
  QVERIFY2(s.loadSetupPreset(id), qPrintable(s.message()));
  QCOMPARE(s.desktopValue("gaps").toInt(), 8);
  s.undo(); QCOMPARE(s.desktopValue("gaps").toInt(), 17); QCOMPARE(s.text("notifications"), before);
  auto invalid = QJsonDocument::fromJson(read(exported)).object();
  invalid["desktop"] = QJsonObject{{"unsupported.key", 12}};
  const auto path = temp.path() + "/invalid-setup.json";
  write(path, QJsonDocument(invalid).toJson());
  const auto count = s.dirtyCount(); const auto themes = s.themes().size();
  QVERIFY(s.importSetupPreset(QUrl::fromLocalFile(path)).isEmpty());
  QCOMPARE(s.dirtyCount(), count); QCOMPARE(s.themes().size(), themes);
  QCOMPARE(s.desktopValue("gaps").toInt(), 17);
  QVERIFY(!QFileInfo::exists(config + "/abyssal/setup-presets/" + id + ".json"));
}
void ConfigTest::scopedShortcutConflicts() {
  write(config + "/tidewm/config.wave", "bind Super+Q { close-window }\nmode resize {\n bind Super+Q { focus-left }\n bind Ctrl+Alt+X { focus-right }\n}\n");
  ConfigStore s(root); const auto id = "wave:" + config + "/tidewm/config.wave";
  QCOMPARE(s.bindings().size(), 3);
  QCOMPARE(s.bindings()[1].toMap()["scope"].toString(), "resize");
  QCOMPARE(s.composeShortcut({"Shift", "Super", "Ctrl"}, "enter"), "Super+Ctrl+Shift+Return");
  QVERIFY(!s.shortcutConflict("Super+Q").isEmpty());
  QVERIFY(s.shortcutConflict("Super+Q", id, 2).isEmpty());
  QVERIFY(!s.shortcutConflict("Alt+Control+x", id, 2).isEmpty());
  QVERIFY(s.removeShortcut(id, 2)); QCOMPARE(s.bindings().size(), 2);
  s.undo(); QCOMPARE(s.bindings().size(), 3);
  QCOMPARE(read(config + "/tidewm/config.wave").count("bind"), 3);
}
void ConfigTest::embeddedWidgetsPreserveUnknown() {
  write(root + "/components/WidgetSchema.js", ".pragma library\nvar registry = {clock:{name:'Clock'}}; function options(id) {return [{key:'date',label:'Date',default:false}];}\n");
  write(config + "/abyssal/layout.json", R"({"version":2,"extra":42,"monitors":{"*":{"custom":true,"panels":[{"edge":"top","extra":"keep","items":[{"id":"clock","date":true,"custom":12},"spacer"]}]}}})");
  ConfigStore s(root); QCOMPARE(s.widgetCatalog().size(), 1);
  QVERIFY(!s.findSettings("Clock").isEmpty());
  const QVariantList items{QVariantMap{{"id","clock"},{"date",false},{"custom",12}}, "spacer", "clock"};
  QVERIFY2(s.editPanelItems("*", 0, items), qPrintable(s.message()));
  QCOMPARE(s.value("layout","extra").toInt(), 42);
  QCOMPARE(s.value("layout","monitors.*.panels.0.extra").toString(), "keep");
  QCOMPARE(s.value("layout","monitors.*.panels.0.items.0.custom").toInt(), 12);
  s.undo(); QCOMPARE(s.value("layout","monitors.*.panels.0.items").toList().size(), 2);
}
void ConfigTest::displayTransactions() {
  const auto bin = temp.path() + "/display-tools";
  const auto log = temp.path() + "/display-commands";
  const auto tool = bin + "/wlr-randr";
  const QByteArray state = R"([{"name":"TEST-1","enabled":true,"position":{"x":0,"y":0},"scale":1,"transform":"normal","modes":[{"width":1280,"height":720,"refresh":60,"current":true}]}])";
  write(tool, "#!/bin/sh\nif [ \"$1\" = --json ]; then\ncat <<'STATE'\n" + state + "\nSTATE\nelse\nprintf '%s\\n' \"$@\" >> '" + log.toUtf8() + "'\nfi\n");
  QFile::setPermissions(tool, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
  const auto oldPath = qgetenv("PATH"); qputenv("PATH", bin.toUtf8() + ":" + oldPath);
  struct Restore { QByteArray path; ~Restore() { qputenv("PATH", path); } } restore{oldPath};
  write(config + "/tidewm/config.wave", "# keep\noutput TEST-1 {\n    position = 0x0 # origin\n    scale = 1\n    transform = normal\n    vrr = false\n}\n");
  ConfigStore s(root); auto candidate = s.displayState(); QCOMPARE(candidate.size(), 1);
  auto output = candidate[0].toMap(); output["scale"] = 1.25; candidate[0] = output;
  QVERIFY(s.testDisplays(candidate)); QCOMPARE(s.displayCountdown(), 15);
  QVERIFY(s.keepDisplays()); QCOMPARE(s.displayCountdown(), 0); QVERIFY(s.displayPreview());
  const auto text = s.text("wave:" + config + "/tidewm/config.wave");
  QVERIFY(text.contains("scale = 1.25")); QVERIFY(text.contains("vrr = false")); QVERIFY(text.contains("# origin"));
  QVERIFY(read(config + "/tidewm/config.wave").contains("scale = 1\n"));
  s.undo(); QVERIFY(!s.displayPreview()); QCOMPARE(s.dirtyCount(), 0);
  output["enabled"] = false; candidate[0] = output; QVERIFY(!s.testDisplays(candidate));
  QVERIFY(s.testDisplays(s.displayState()));
  QVERIFY(QMetaObject::invokeMethod(&s, "revertDisplays")); QVERIFY(!s.displayPreview());
  QVERIFY(read(log).contains("1.25"));
}

void ConfigTest::systemSettingsAreScopedAndTransactional() {
  const auto bin = temp.path() + "/system-tools";
  const auto log = temp.path() + "/audio-commands";
  const auto data = temp.path() + "/system-data";
  const auto oldData = qgetenv("XDG_DATA_HOME"); qputenv("XDG_DATA_HOME", data.toUtf8());
  const auto oldPath = qgetenv("PATH"); qputenv("PATH", bin.toUtf8() + ":" + oldPath);
  struct Restore { QByteArray path, data; ~Restore() { qputenv("PATH",path); qputenv("XDG_DATA_HOME",data); qunsetenv("SETTINGS_FAIL_AUDIO"); } } restore{oldPath,oldData};
  write(data + "/applications/settings-test-editor.desktop", "[Desktop Entry]\nType=Application\nName=Settings test editor\nExec=true\nMimeType=text/plain;\n");
  write(config + "/mimeapps.list", "# shared preferences stay untouched\n");
  write(config + "/tidewm-mimeapps.list", "# TideWM\n[Other]\ncustom=keep\n");
  const auto tool = bin + "/pactl";
  write(tool, "#!/bin/sh\nif [ \"$1\" = --format=json ]; then\nif [ \"$2\" = info ]; then\necho '{\"default_sink_name\":\"test-sink\",\"default_source_name\":\"test-source\"}'\nelse\nif [ \"$3\" = sinks ]; then name=test-sink; else name=test-source; fi\nprintf '[{\"name\":\"%s\",\"description\":\"Test device\",\"mute\":false,\"volume\":{\"mono\":{\"value_percent\":\"40%%\"}}}]\\n' \"$name\"\nfi\nelse\nprintf '%s ' \"$@\" >> '" + log.toUtf8() + "'\nprintf '\\n' >> '" + log.toUtf8() + "'\nif [ \"$1\" = set-sink-mute ] && [ \"$3\" = 1 ] && [ \"$SETTINGS_FAIL_AUDIO\" = 1 ]; then exit 1; fi\nfi\n");
  QFile::setPermissions(tool, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
  ConfigStore s(root);
  QVERIFY(s.setDefaultApplication("Text editor", "settings-test-editor.desktop"));
  QVERIFY(s.text("mimeapps").contains("custom=keep"));
  QVERIFY(!s.setDefaultApplication("Text editor", "missing.desktop"));
  QVERIFY(s.soundState()["available"].toBool());
  s.setValue("sound", "outputVolume", 65); s.setValue("sound", "outputMuted", true);
  qputenv("SETTINGS_FAIL_AUDIO", "1");
  QVERIFY(!s.apply());
  QVERIFY(!QFileInfo::exists(config + "/abyssal/sound.json"));
  QVERIFY(!read(config + "/tidewm-mimeapps.list").contains("settings-test-editor"));
  QVERIFY(read(log).contains("set-sink-volume test-sink 40%"));
  qunsetenv("SETTINGS_FAIL_AUDIO");
  QVERIFY2(s.apply(), qPrintable(s.message()));
  QVERIFY(read(config + "/tidewm-mimeapps.list").contains("text/plain=settings-test-editor.desktop;"));
  QCOMPARE(read(config + "/mimeapps.list"), QByteArray("# shared preferences stay untouched\n"));
  QCOMPARE(s.dirtyCount(), 0);
}


void ConfigTest::windowRulesPreserveSourcesAndRejectStaleEdits() {
  const auto main = config + "/tidewm/config.wave";
  const auto inc = config + "/tidewm/apps.wave";
  const QByteArray first = "rule {\n    app_id = kitty\n    opacity = 0.8 # first rule\n    border {\n        width = 3\n    }\n}\n";
  const QByteArray second = "rule {\n    title = \"A } # B\"\n    opacity = 0.6 # preserve me\n    custom_future = keep\n}\n";
  write(main, "include \"apps.wave\"\nrule {\n    app_id = parent\n    float = true\n}\n");
  write(inc, first + second);
  ConfigStore store(root);
  const auto list = store.windowRules();
  QCOMPARE(list.size(), 3);
  QCOMPARE(list[0].toMap()["title"].toString(), QString("kitty"));
  QCOMPARE(list[1].toMap()["title"].toString(), QString("A } # B"));
  QCOMPARE(list[2].toMap()["title"].toString(), QString("parent"));
  const auto selected = list[1].toMap();
  const auto id = selected["document"].toString(), token = selected["token"].toString();
  auto changed = store.setWindowRule(id, token, "opacity", 0.9);
  QVERIFY2(!changed.isEmpty(), qPrintable(store.message()));
  QVERIFY(store.text(id).startsWith(QString::fromUtf8(first)));
  QVERIFY(store.text(id).contains("opacity = 0.9 # preserve me"));
  QVERIFY(store.text(id).contains("custom_future = keep"));
  QCOMPARE(read(inc), first + second);
  const auto before = store.text(id);
  QVERIFY(store.setWindowRule(id, token, "opacity", 0.1).isEmpty());
  QCOMPARE(store.text(id), before);
  QVERIFY(store.setWindowRule(id, changed["token"].toString(), "opacity", 2).isEmpty());
  QVERIFY(store.setWindowRule(id, changed["token"].toString(), "title", QVariant()).isEmpty());
  QCOMPARE(store.text(id), before);
  changed = store.setWindowRule(id, changed["token"].toString(), "opacity", QVariant());
  QVERIFY(!changed.isEmpty());
  QVERIFY(!changed["values"].toMap().contains("opacity"));
  QVERIFY(store.text(id).contains("# preserve me"));
  const auto firstRule = store.windowRules()[0].toMap();
  QVERIFY(store.setWindowRule(id, firstRule["token"].toString(), "border", "off").isEmpty());
  auto updatedFirst = store.setWindowRule(id, firstRule["token"].toString(), "block_capture", false);
  QVERIFY(!updatedFirst.isEmpty());
  QCOMPARE(updatedFirst["values"].toMap()["block_capture"].toBool(), false);
  QVERIFY(store.text(id).contains("    border {\n        width = 3\n    }"));
  QVERIFY2(store.apply(), qPrintable(store.message()));
  QCOMPARE(store.dirtyCount(), 0);
  QVERIFY(read(inc).contains("custom_future = keep"));
}

void ConfigTest::windowRulesDraftLifecycle() {
  const auto main = config + "/tidewm/config.wave";
  write(main, "# Keep the parent exactly\ngaps = 8\n");
  ConfigStore store(root);
  auto rule = store.addWindowRule({{"app_id", "Kitty \"quoted\" \\ literal"}});
  QVERIFY2(!rule.isEmpty(), qPrintable(store.message()));
  QCOMPARE(store.windowRules().size(), 1);
  QCOMPARE(read(main), QByteArray("# Keep the parent exactly\ngaps = 8\n"));
  QVERIFY(!QFileInfo::exists(config + "/tidewm/abyssal-window-rules.wave"));
  store.undo();
  QVERIFY(store.windowRules().isEmpty());
  QCOMPARE(store.dirtyCount(), 0);
  store.redo();
  QCOMPARE(store.windowRules().size(), 1);
  rule = store.windowRules()[0].toMap();
  QCOMPARE(rule["values"].toMap()["app_id"].toString(), QString("Kitty \"quoted\" \\ literal"));
  auto next = store.setWindowRule(rule["document"].toString(), rule["token"].toString(), "on_workspace", 2);
  QVERIFY(!next.isEmpty());
  QVERIFY(store.setWindowRule(next["document"].toString(), next["token"].toString(), "float", true).isEmpty());
  QVERIFY(store.setWindowRule(next["document"].toString(), next["token"].toString(), "on_workspace", 2.5).isEmpty());
  QVERIFY(store.setWindowRule(next["document"].toString(), next["token"].toString(), "glass", "invented").isEmpty());
  QVERIFY2(store.apply(), qPrintable(store.message()));
  QCOMPARE(store.windowRules().size(), 1);
  rule = store.windowRules()[0].toMap();
  QVERIFY(store.removeWindowRule(rule["document"].toString(), rule["token"].toString()));
  QVERIFY(store.windowRules().isEmpty());
  store.undo();
  QCOMPARE(store.windowRules().size(), 1);
  rule = store.windowRules()[0].toMap();
  next = store.setWindowRule(rule["document"].toString(), rule["token"].toString(), "opacity", 0.7);
  QVERIFY(!next.isEmpty());
  write(main, "# External edit\ngaps = 9\n");
  QVERIFY(!store.apply());
  QCOMPARE(read(main), QByteArray("# External edit\ngaps = 9\n"));
  // Dynamic/compact rules remain visible without offering destructive edits.
  write(main, "rule { app_id = kitty }\nrule {\n app_id = @variable\n opacity = 0.8\n}\n");
  store.reload();
  QCOMPARE(store.windowRules().size(), 2);
  rule = store.windowRules()[0].toMap();
  QVERIFY(rule["readOnly"].toBool());
  QVERIFY(!store.removeWindowRule(rule["document"].toString(), rule["token"].toString()));
  QVERIFY(store.addWindowRule({}).isEmpty());
}


void ConfigTest::windowRulesReuseIncludedSymlink() {
  const auto path = config + "/tidewm/abyssal-window-rules.wave";
  const auto alias = config + "/tidewm/rules-alias.wave";
  const auto main = config + "/tidewm/config.wave";
  write(path, "rule {\n app_id = existing\n opacity = 0.9\n}\n");
  QVERIFY(QFile::link(path, alias));
  const QByteArray original = "include \"rules-alias.wave\"\n# keep this include\n";
  write(main, original);
  ConfigStore store(root);
  const auto rule = store.addWindowRule({{"app_id", "added"}});
  QVERIFY2(!rule.isEmpty(), qPrintable(store.message()));
  QCOMPARE(store.windowRules().size(), 2);
  QCOMPARE(store.text("wave:" + main), QString::fromUtf8(original));
  QCOMPARE(rule["document"].toString(), QString("wave:" + alias));
  QVERIFY2(store.apply(), qPrintable(store.message()));
  QCOMPARE(read(main), original);
  QVERIFY(QFileInfo(alias).isSymLink());
  QVERIFY(read(path).contains("added"));
  // A malformed managed file must not leave an include or half-added draft.
  write(main, "# no includes\n");
  write(path, "rule {\n app_id = broken\n");
  store.reload();
  QVERIFY(store.addWindowRule({{"app_id", "new"}}).isEmpty());
  QCOMPARE(store.dirtyCount(), 0);
  QCOMPARE(read(main), QByteArray("# no includes\n"));
}
