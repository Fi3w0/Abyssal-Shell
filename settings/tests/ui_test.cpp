#include "../src/ConfigStore.h"
#include <QDir>
#include <QColor>
#include <QFile>
#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>
#include <QLocalSocket>
#include <QProcess>
#include <QScopeGuard>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QtTest>
#include <functional>

class UiTest : public QObject {
  Q_OBJECT
  QTemporaryDir temp;
  QString config;
  QStringList warnings;
  static UiTest *current;
  static QQuickItem *findItem(QQuickItem *item, const QString &name) {
    if (item->objectName() == name)
      return item;
    for (auto child : item->childItems())
      if (auto result = findItem(child, name))
        return result;
    return nullptr;
  }
  static void messages(QtMsgType type, const QMessageLogContext &,
                       const QString &message) {
    if (type == QtWarningMsg && current)
      current->warnings << message;
  }
  void write(const QString &path, const QByteArray &text) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly));
    file.write(text);
  }
private slots:
  void initTestCase() {
    config =
        qEnvironmentVariable("SETTINGS_NESTED_CONFIG", temp.path() + "/config");
    qputenv("XDG_CONFIG_HOME", config.toUtf8());
    qputenv("XDG_STATE_HOME", (temp.path() + "/state").toUtf8());
    QQuickStyle::setStyle("Basic");
    QGuiApplication::setDesktopFileName("org.abyssal.Settings");
    current = this;
    qInstallMessageHandler(messages);
  }
  void cleanupTestCase() {
    qInstallMessageHandler(nullptr);
    current = nullptr;
  }
  void pages_data() {
    QTest::addColumn<QString>("theme");
    QTest::addColumn<QString>("density");
    QTest::addColumn<QSize>("size");
    for (const auto &theme :
         {"abyssal-tide", "trench-violet", "kelp-forest", "ember-vent"})
      for (const auto &density : {"compact", "normal", "roomy"})
        for (const auto &size : {QSize(860, 560), QSize(1920, 1080)})
          QTest::newRow(qPrintable(
              QString("%1-%2-%3").arg(theme, density).arg(size.width())))
              << QString(theme) << QString(density) << size;
  }
  void pages() {
    QFETCH(QString, theme);
    QFETCH(QString, density);
    QFETCH(QSize, size);
    warnings.clear();
    write(config + "/abyssal/appearance.json",
          "{\"theme\":\"" + theme.toUtf8() + "\"}");
    write(config + "/abyssal/settings.json",
          "{\"reduceMotion\":true,\"density\":\"" + density.toUtf8() + "\"}");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "appearance");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(size);
    for (const auto &page :
         {"appearance", "appLook", "wallpaper", "panels", "keybinds", "layout", "windows", "workspaces",
          "motion", "rules", "keyboard", "mouse", "touchpad", "autostart", "updates", "notifications", "idle",
          "account", "files"}) {
      window->setProperty("page", page);
      QTest::qWait(20);
      QVERIFY2(warnings.isEmpty(),
               qPrintable(QString(page) + ": " + warnings.join('\n')));
      std::function<void(QQuickItem *)> checkBounds = [&](QQuickItem *item) {
        const auto name = item->objectName();
        if (item->isVisible() &&
            (name == "stepper" || name == "slider" || name == "choice" ||
             name.startsWith("engine-"))) {
          const auto rect = item->mapRectToScene(item->boundingRect());
          QVERIFY2(rect.left() >= -0.5 && rect.right() <= window->width() + 0.5,
                   qPrintable(QString(page) + ": clipped " + name));
        }
        for (auto child : item->childItems())
          checkBounds(child);
      };
      checkBounds(window->contentItem());
    }
    // A theme switch must recolour the existing window, including the
    // background.
    store.setValue("appearance", "theme",
                   theme == "kelp-forest" ? "ember-vent" : "kelp-forest");
    store.setValue("settings", "backgroundStyle", "solid");
    window->setProperty("page", "appLook");
    QTest::qWait(100);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    QVERIFY(store.dirtyCount() > 0);
    // Discard must restore both theme and this app's preview preferences.
    store.reload();
    QTest::qWait(100);
    QCOMPARE(store.dirtyCount(), 0);
    QCOMPARE(store.value("appearance", "theme").toString(), theme);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void navigationScrollsToExpert_data() {
    QTest::addColumn<int>("width");
    QTest::addColumn<QString>("density");
    for (int width : {860, 1000})
      for (const auto density : {"compact", "normal", "roomy"})
        QTest::newRow(qPrintable(QString("%1-%2").arg(width).arg(density)))
            << width << QString(density);
  }
  void navigationScrollsToExpert() {
    QFETCH(int, width);
    QFETCH(QString, density);
    warnings.clear();
    write(config + "/abyssal/settings.json",
          "{\"reduceMotion\":true,\"density\":\"" + density.toUtf8() + "\"}");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "appearance");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(width, 560);
    QTest::qWait(100);
    QQmlExpression expandAll(engine.rootContext(), window, "navigationGroups.forEach(g => setGroupExpanded(g.title, true))");
    expandAll.evaluate();
    QVERIFY2(!expandAll.hasError(), qPrintable(expandAll.error().toString()));
    QTest::qWait(40);
    auto navigation = findItem(window->contentItem(), "navigationScroll");
    auto expert = findItem(window->contentItem(), "navigation-files");
    auto first = findItem(window->contentItem(), "navigation-appearance");
    QVERIFY(navigation && expert && first);
    auto flickable = qvariant_cast<QObject *>(navigation->property("contentItem"));
    QVERIFY(flickable);
    QVERIFY(navigation->property("contentHeight").toDouble() > navigation->height());
    const auto viewport = navigation->mapRectToScene(navigation->boundingRect());
    for (int i = 0; i < 80 && !viewport.contains(expert->mapRectToScene(expert->boundingRect()).center()); ++i) {
      QTest::wheelEvent(window, viewport.center(), QPoint(0, -120));
      QTest::qWait(20);
    }
    QTRY_VERIFY(flickable->property("contentY").toDouble() > 0);
    QTRY_VERIFY(!flickable->property("moving").toBool());
    auto buttonRect = expert->mapRectToScene(expert->boundingRect());
    QVERIFY2(viewport.contains(buttonRect.center()), "Expert must scroll into view");
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, buttonRect.center().toPoint());
    QTRY_COMPARE(window->property("page").toString(), QString("files"));
    first->forceActiveFocus();
    QTest::qWait(30);
    QVERIFY(viewport.contains(first->mapRectToScene(first->boundingRect()).center()));
    expert->forceActiveFocus();
    QTest::qWait(30);
    QVERIFY(viewport.contains(expert->mapRectToScene(expert->boundingRect()).center()));
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void windowRulesLiveApply() {
    if (!qEnvironmentVariableIsSet("SETTINGS_TEST_RULES")) QSKIP("Run only inside the owned nested compositor");
    const auto ipc = qEnvironmentVariable("TIDEWM_SOCKET");
    QVERIFY(!ipc.isEmpty());
    QLocalSocket events;
    events.connectToServer(ipc);
    QVERIFY(events.waitForConnected(1500));
    events.write("{\"request\":\"subscribe\",\"events\":[\"config\"]}\n");
    QVERIFY(events.waitForBytesWritten(1500));
    QVERIFY(events.waitForReadyRead(1500));
    events.readAll();
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    auto rule = store.addWindowRule({{"app_id", "settings-rule-check"}});
    QVERIFY2(!rule.isEmpty(), qPrintable(store.message()));
    rule = store.setWindowRule(rule["document"].toString(), rule["token"].toString(), "float", true);
    QVERIFY(!rule.isEmpty());
    rule = store.setWindowRule(rule["document"].toString(), rule["token"].toString(), "pin", true);
    QVERIFY(!rule.isEmpty());
    QVERIFY2(store.apply(), qPrintable(store.message()));
    QByteArray configEvents;
    QTRY_VERIFY_WITH_TIMEOUT(([&] { configEvents += events.readAll(); return configEvents.contains("config-reloaded"); })(), 5000);
    QProcess terminal;
    terminal.start("kitty", {"--class", "settings-rule-check", "-o", "confirm_os_window_close=0", "-e", "sleep", "30"});
    auto cleanup = qScopeGuard([&] { terminal.kill(); terminal.waitForFinished(3000); });
    QVERIFY(terminal.waitForStarted(3000));
    QVariantMap observed;
    const auto matches = [&] {
      QLocalSocket socket;
      socket.connectToServer(ipc);
      if (!socket.waitForConnected(1000)) return false;
      socket.write("{\"request\":\"windows\"}\n");
      if (!socket.waitForBytesWritten(1000) || !socket.waitForReadyRead(1000)) return false;
      for (const auto &entry : QJsonDocument::fromJson(socket.readAll()).object()["data"].toArray()) {
        const auto window = entry.toObject();
        if (window["app_id"].toString() == "settings-rule-check") {
          observed = window.toVariantMap();
          return window["floating"].toBool() && window["pinned"].toBool();
        }
      }
      return false;
    };
    QTRY_VERIFY_WITH_TIMEOUT(matches(), 10000);
    qInfo().noquote() << "Verified rule placement through nested IPC:" << QJsonDocument::fromVariant(observed).toJson(QJsonDocument::Compact);
  }
  void visualRefinements() {
    warnings.clear();
    write(config + "/abyssal/settings.json", "{\"reduceMotion\":true}");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "windows");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    window->resize(1180, 780);
    QTest::qWait(80);
    auto windows = findItem(window->contentItem(), "navigation-windows");
    auto appearance = findItem(window->contentItem(), "navigation-appearance");
    auto category = findItem(window->contentItem(), "navigation-group-desktop");
    auto preview = findItem(window->contentItem(), "behaviorPreview");
    auto expand = findItem(window->contentItem(), "expandBehaviorPreview");
    QVERIFY(windows && appearance && category && preview && expand);
    QVERIFY(windows->isVisible());
    QVERIFY(!appearance->isVisible());
    QVERIFY(preview->height() <= 140);
    const auto compactHeight = preview->height();
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, expand->mapRectToScene(expand->boundingRect()).center().toPoint());
    QTRY_VERIFY(preview->height() > compactHeight + 80);
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, expand->mapRectToScene(expand->boundingRect()).center().toPoint());
    QTRY_COMPARE(preview->height(), compactHeight);
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, category->mapRectToScene(category->boundingRect()).center().toPoint());
    QTRY_VERIFY(!windows->isVisible());
    category->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Right);
    QTRY_VERIFY(windows->isVisible());
    window->setProperty("page", "files");
    QTest::qWait(50);
    auto expert = findItem(window->contentItem(), "navigation-files");
    QVERIFY(expert && expert->isVisible());
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void windowRulesEditor_data() {
    QTest::addColumn<QSize>("size");
    QTest::addColumn<QString>("density");
    for (auto size : {QSize(860, 560), QSize(1180, 780)})
      for (auto density : {"compact", "normal", "roomy"})
        QTest::newRow(qPrintable(QString("%1-%2").arg(size.width()).arg(density))) << size << QString(density);
  }
  void windowRulesEditor() {
    QFETCH(QSize, size);
    QFETCH(QString, density);
    warnings.clear();
    write(config + "/abyssal/settings.json", "{\"reduceMotion\":true,\"density\":\"" + density.toUtf8() + "\"}");
    write(config + "/tidewm/config.wave", "rule {\n app_id = kitty\n opacity = 0.75\n float = true\n # Keep this comment\n}\nrule {\n app_id = browser\n glass = frost\n}\n");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "rules");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    window->resize(size);
    QTest::qWait(120);
    auto page = findItem(window->contentItem(), "windowRulesPage");
    auto list = findItem(window->contentItem(), "windowRulesList");
    QVERIFY(page && list);
    QCOMPARE(page->property("entries").toList().size(), 2);
    // Select a real list delegate, including the stacked layout on a small window.
    auto delegate = qvariant_cast<QQuickItem *>(list->property("currentItem"));
    QVERIFY(delegate);
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, delegate->mapRectToScene(delegate->boundingRect()).center().toPoint());
    QTest::qWait(80);
    auto editor = findItem(window->contentItem(), "windowRuleEditorScroll");
    QVERIFY(editor && editor->isVisible());
    auto opacity = findItem(window->contentItem(), "rule-field-opacity");
    QVERIFY(opacity);
    auto input = findItem(opacity, "realValue");
    QVERIFY(input);
    // Scroll the actual editor to a property and edit its value through the UI.
    auto flick = qvariant_cast<QObject *>(editor->property("contentItem"));
    QVERIFY(flick);
    flick->setProperty("contentY", std::max(0.0, opacity->mapToItem(qobject_cast<QQuickItem *>(flick), QPointF()).y() - 70));
    QTest::qWait(40);
    input->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
    for (char ch : QByteArray("0.55")) QTest::keyClick(window, ch);
    QTest::keyClick(window, Qt::Key_Tab);
    QTRY_COMPARE(store.windowRules()[0].toMap()["values"].toMap()["opacity"].toDouble(), 0.55);
    QVERIFY(store.text("wave:" + config + "/tidewm/config.wave").contains("# Keep this comment"));
    QCOMPARE(store.windowRules()[1].toMap()["values"].toMap()["glass"].toString(), QString("frost"));
    store.undo();
    QTRY_COMPARE(store.windowRules()[0].toMap()["values"].toMap()["opacity"].toDouble(), 0.75);
    QTest::qWait(40);
    auto unset = findItem(window->contentItem(), "unset-rule-opacity");
    QVERIFY(unset && unset->isVisible());
    unset->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QTRY_VERIFY(!store.windowRules()[0].toMap()["values"].toMap().contains("opacity"));
    store.undo();
    QTRY_COMPARE(store.windowRules()[0].toMap()["values"].toMap()["opacity"].toDouble(), 0.75);
    QTest::qWait(40);
    if (page->property("compact").toBool()) {
      auto back = findItem(window->contentItem(), "backToWindowRules");
      QVERIFY(back && back->isVisible());
      QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, back->mapRectToScene(back->boundingRect()).center().toPoint());
      QTRY_VERIFY(list->isVisible());
    }
    auto add = findItem(window->contentItem(), "addWindowRule");
    QVERIFY(add && add->isVisible());
    add->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QTest::qWait(40);
    auto condition = findItem(window->contentItem(), "newRuleCondition");
    auto confirm = findItem(window->contentItem(), "confirmNewRule");
    QVERIFY(condition && confirm && condition->isVisible());
    condition->forceActiveFocus();
    for (char ch : QByteArray("new-app")) QTest::keyClick(window, ch);
    confirm->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QTRY_COMPARE(store.windowRules().size(), 3);
    QTest::qWait(50);
    QCOMPARE(page->property("selected").toMap()["title"].toString(), QString("new-app"));
    const auto capture = qEnvironmentVariable("SETTINGS_PREVIEW_CAPTURE");
    if (!capture.isEmpty()) { QDir().mkpath(capture); window->grabWindow().save(capture + QString("/rules-%1-%2.png").arg(size.width()).arg(density)); }
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void configEditor_data() {
    QTest::addColumn<QSize>("size");
    QTest::addColumn<QString>("density");
    for (const auto size : {QSize(860, 560), QSize(1180, 780)})
      for (const auto density : {"compact", "normal", "roomy"})
        QTest::newRow(qPrintable(QString("%1-%2").arg(size.width()).arg(density)))
            << size << QString(density);
  }
  void configEditor() {
    QFETCH(QSize, size);
    QFETCH(QString, density);
    warnings.clear();
    write(config + "/abyssal/settings.json",
          "{\"reduceMotion\":true,\"density\":\"" + density.toUtf8() + "\"}");
    const auto mainPath = config + "/tidewm/config.wave";
    const auto includePath = config + "/tidewm/expert-input.wave";
    QByteArray contents = "include \"expert-input.wave\"\n";
    contents += "# " + QByteArray(400, 'w') + "\n";
    for (int i = 0; i < 160; ++i)
      contents += "# option " + QByteArray::number(i) + "\n";
    contents += "# needle first\n# NEEDLE second\n# literal.[x] = yes\n";
    write(mainPath, contents);
    write(includePath, "# Included input preferences\n# special.window_rule = keep\n");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "files");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(size);
    window->requestActivate();
    QTest::qWait(100);
    auto page = findItem(window->contentItem(), "configFilesPage");
    auto editor = findItem(window->contentItem(), "configEditor");
    auto viewport = findItem(window->contentItem(), "configEditorScroll");
    auto find = findItem(window->contentItem(), "configFind");
    auto search = findItem(window->contentItem(), "configSearch");
    auto wrap = findItem(window->contentItem(), "configWrap");
    auto line = findItem(window->contentItem(), "configGoToLine");
    auto list = findItem(window->contentItem(), "configFileList");
    QVERIFY(page && editor && viewport && find && search && wrap && line && list);
    auto open = [&](const QString &id) {
      QVERIFY(QMetaObject::invokeMethod(page, "openDocument", Q_ARG(QVariant, id),
                                       Q_ARG(QVariant, 0), Q_ARG(QVariant, 0)));
      QTest::qWait(20);
    };
    const auto mainId = "wave:" + mainPath;
    open(mainId);
    QVERIFY(viewport->height() >= 80);
    QVERIFY(viewport->property("contentHeight").toDouble() > viewport->height());
    QVERIFY(viewport->property("contentWidth").toDouble() > viewport->width());
    const auto center = viewport->mapToScene(viewport->boundingRect().center());
    QTest::wheelEvent(window, center, QPoint(0, -120));
    QTRY_VERIFY(viewport->property("contentY").toDouble() > 0);
    QTest::wheelEvent(window, center, QPoint(-120, 0));
    QTRY_VERIFY(viewport->property("contentX").toDouble() > 0);
    QTest::keyClick(window, Qt::Key_F, Qt::ControlModifier);
    QTRY_VERIFY(find->hasActiveFocus());
    find->setProperty("text", "needle");
    QTest::keyClick(window, Qt::Key_Return);
    QCOMPARE(editor->property("selectedText").toString(), QString("needle"));
    QVERIFY(viewport->property("contentY").toDouble() > viewport->height());
    QTest::keyClick(window, Qt::Key_F3);
    QCOMPARE(editor->property("selectedText").toString(), QString("NEEDLE"));
    QTest::keyClick(window, Qt::Key_F3);
    QCOMPARE(editor->property("selectedText").toString(), QString("needle"));
    auto matchCase = findItem(window->contentItem(), "configMatchCase");
    auto matchCount = findItem(window->contentItem(), "configMatchCount");
    QVERIFY(matchCase && matchCount);
    matchCase->setProperty("checked", true);
    QVERIFY(matchCount->property("text").toString().endsWith("/1"));
    find->setProperty("text", "literal.[x]");
    QVERIFY(matchCount->property("text").toString().endsWith("/1"));
    QTest::keyClick(window, Qt::Key_Return);
    QCOMPARE(editor->property("selectedText").toString(), QString("literal.[x]"));
    wrap->setProperty("checked", true);
    QTest::qWait(30);
    QVERIFY2(viewport->property("contentWidth").toDouble() <= viewport->width() + 1,
             qPrintable(QString("Viewport %1 content %2 editor %3 mode %4")
                 .arg(viewport->width()).arg(viewport->property("contentWidth").toDouble())
                 .arg(editor->width()).arg(editor->property("wrapMode").toInt())));
    QTest::keyClick(window, Qt::Key_G, Qt::ControlModifier);
    QTRY_VERIFY(line->hasActiveFocus());
    line->setProperty("text", "80");
    QTest::keyClick(window, Qt::Key_Return);
    QCOMPARE(page->property("cursorLine").toInt(), 80);
    // Typing and undo update the draft without a full editor reset.
    QTest::keyClick(window, Qt::Key_X);
    QVERIFY(store.text(mainId) != QString::fromUtf8(contents));
    QTest::keyClick(window, Qt::Key_Z, Qt::ControlModifier);
    QCOMPARE(store.text(mainId), QString::fromUtf8(contents));
    QTest::keyClick(window, Qt::Key_X);
    const auto draft = store.text(mainId);
    QTest::keyClick(window, Qt::Key_F, Qt::ControlModifier | Qt::ShiftModifier);
    QTRY_VERIFY(search->hasActiveFocus());
    search->setProperty("text", "special.window_rule");
    QTRY_COMPARE(list->property("count").toInt(), 1);
    QTest::keyClick(window, Qt::Key_Return);
    QTRY_COMPARE(page->property("documentId").toString(), "wave:" + includePath);
    QTRY_COMPARE(editor->property("selectedText").toString(), QString("special.window_rule"));
    open(mainId);
    QCOMPARE(editor->property("text").toString(), draft);
    QFile original(mainPath);
    QVERIFY(original.open(QIODevice::ReadOnly));
    QCOMPARE(original.readAll(), contents);
    search->setProperty("text", "no_such_setting_1234");
    QTRY_COMPARE(list->property("count").toInt(), 0);
    search->setProperty("text", "");
    open("theme:abyssal-tide");
    QVERIFY(editor->property("readOnly").toBool());
    const auto shipped = editor->property("text").toString();
    QTest::keyClick(window, Qt::Key_X);
    QCOMPARE(store.text("theme:abyssal-tide"), shipped);
    for (auto item : {viewport, search, find, wrap, line, list}) {
      const auto rect = item->mapRectToScene(item->boundingRect());
      QVERIFY2(rect.left() >= 0 && rect.right() <= window->width() &&
               rect.top() >= 0 && rect.bottom() <= window->height(),
               qPrintable("Clipped control: " + item->objectName()));
    }
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void themeAndPanelPresets() {
    warnings.clear();
    write(config + "/abyssal/appearance.json", R"({"theme":"abyssal-tide"})");
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    write(config + "/abyssal/layout.json", R"({"version":2,"monitors":{"*":{"panels":[]}}})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "appearance");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(QSize(1180, 1400));
    QTest::qWait(100);
    auto control = [&](const QString &name) { return findItem(window->contentItem(), name); };
    auto click = [&](const QString &name) {
      auto item = control(name);
      QVERIFY2(item, qPrintable(name));
      QVERIFY2(item->isVisible(), qPrintable(name));
      QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                       item->mapToScene(item->boundingRect().center()).toPoint());
      QTest::qWait(30);
    };
    auto type = [&](const QString &name, const QString &text) {
      auto item = control(name);
      QVERIFY2(item, qPrintable(name));
      item->forceActiveFocus();
      QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
      for (const auto character : text.toLatin1())
        QTest::keyClick(window, character);
    };
    type("colourHex", "#12ab34");
    QTest::keyClick(window, Qt::Key_Return);
    QTest::qWait(50);
    const auto theme = store.value("appearance", "theme").toString();
    QVERIFY(theme != "abyssal-tide");
    QCOMPARE(store.value("theme:" + theme, "colors.accent").toString(), "#12ab34");
    click("colourPlane");
    const QColor picked(store.value("theme:" + theme, "colors.accent").toString());
    QVERIFY(qAbs(picked.hsvSaturationF() - .5) < .03);
    QVERIFY(qAbs(picked.valueF() - .5) < .03);
    auto hue = control("colourHue");
    QVERIFY(hue);
    hue->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Home);
    QTest::qWait(30);
    const QColor redHue(store.value("theme:" + theme, "colors.accent").toString());
    QVERIFY(redHue.hsvHueF() < .01);
    type("colourHex", "#12ab34");
    QTest::keyClick(window, Qt::Key_Return);
    click("themeSaveAs");
    type("themePresetName", "UI ocean");
    click("themeSavePreset");
    const auto savedTheme = store.value("appearance", "theme").toString();
    QCOMPARE(store.value("theme:" + savedTheme, "name").toString(), "UI ocean");
    window->setProperty("page", "panels");
    QTest::qWait(50);
    auto panelsPage = findItem(window->contentItem(), "panelsPage");
    QVERIFY(panelsPage);
    QVERIFY(QMetaObject::invokeMethod(panelsPage, "selectOutput", Q_ARG(QVariant, "*")));
    click("addPanel");
    click("panelsSaveAs");
    type("panelsPresetName", "UI panels");
    click("panelsSavePreset");
    const auto snapshots = store.panelPresets();
    QVERIFY(!snapshots.isEmpty());
    click("addPanel");
    QCOMPARE(store.value("layout", "monitors").toMap()["*"].toMap()["panels"].toList().size(), 2);
    click("loadPanelPreset");
    QCOMPARE(store.value("layout", "monitors").toMap()["*"].toMap()["panels"].toList().size(), 1);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    QVERIFY(store.apply());
    store.reload();
    QCOMPARE(store.value("appearance", "theme").toString(), savedTheme);
    QCOMPARE(store.value("theme:" + savedTheme, "colors.accent").toString(), "#12ab34");
    QCOMPARE(store.panelPresets().size(), snapshots.size());
    window->hide();
  }
  void minimizeAndRestore() {
    warnings.clear();
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "windows");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY(!engine.rootObjects().isEmpty());
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    QTest::qWait(100);
    auto button = findItem(window->contentItem(), "minimizeWindow");
    QVERIFY(button);
    store.setValue("settings", "fontSize", 14);
    const auto dirty = store.dirtyCount();
    QVERIFY(dirty > 0);
    window->setProperty("hideOnMinimize", true);
    auto clickMinimize = [&] {
      QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                       button->mapToScene(button->boundingRect().center()).toPoint());
    };
    clickMinimize();
    QTRY_VERIFY(!window->isVisible());
    QCOMPARE(window->property("hiddenByMinimize").toBool(), true);
    QVERIFY(QMetaObject::invokeMethod(window, "restoreWindow"));
    QTRY_VERIFY(window->isVisible());
    QCOMPARE(window->property("page").toString(), QString("windows"));
    QCOMPARE(store.dirtyCount(), dirty);
    QCOMPARE(store.value("settings", "fontSize").toInt(), 14);
    // The offscreen platform accepts all requested window states. A real
    // compositor may refuse maximization (e.g. a forced-floating test rule)
    // or minimization; exercise those restoration paths deterministically.
    if (QGuiApplication::platformName() != "offscreen") {
      window->hide();
      return;
    }
    window->showMaximized();
    QTRY_COMPARE(window->visibility(), QWindow::Maximized);
    QTest::qWait(50);
    clickMinimize();
    QTRY_VERIFY(!window->isVisible());
    QVERIFY(QMetaObject::invokeMethod(window, "restoreWindow"));
    QTRY_COMPARE(window->visibility(), QWindow::Maximized);
    QCOMPARE(store.dirtyCount(), dirty);
    window->setProperty("hideOnMinimize", false);
    QVERIFY(QMetaObject::invokeMethod(window, "minimizeWindow"));
    QTRY_COMPARE(window->visibility(), QWindow::Minimized);
    QVERIFY(QMetaObject::invokeMethod(window, "restoreWindow"));
    QTRY_VERIFY(window->isVisible());
    window->hide();
  }


  void liveDisplayRollback() {
    if (!qEnvironmentVariableIsSet("SETTINGS_TEST_DISPLAY")) QSKIP("Run only inside the owned nested compositor");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    const auto baseline = store.displayState(); QVERIFY(!baseline.isEmpty());
    auto candidate = baseline; auto output = candidate[0].toMap();
    const auto scale = output["scale"].toDouble(); output["scale"] = scale == 1.25 ? 1. : 1.25; candidate[0] = output;
    QVERIFY2(store.testDisplays(candidate), qPrintable(store.message()));
    QCOMPARE(store.displayState()[0].toMap()["scale"], output["scale"]);
    QVERIFY(!store.apply()); // A timed test must be confirmed first.
    QTRY_VERIFY_WITH_TIMEOUT(!store.displayPreview(), 18000);
    QCOMPARE(store.displayState()[0].toMap()["scale"].toDouble(), scale);
    QVERIFY2(store.testDisplays(candidate), qPrintable(store.message()));
    QVERIFY2(store.keepDisplays(), qPrintable(store.message()));
    QVERIFY(store.dirtyCount() > 0);
    QVERIFY2(store.apply(), qPrintable(store.message()));
    QVERIFY(!store.displayPreview());
    QCOMPARE(store.displayState()[0].toMap()["scale"], output["scale"]);
    QVERIFY2(store.testDisplays(baseline), qPrintable(store.message()));
    QVERIFY(store.keepDisplays()); QVERIFY2(store.apply(), qPrintable(store.message()));
    QCOMPARE(store.displayState()[0].toMap()["scale"].toDouble(), scale);
  }


  void motionPreviewWithWideScrollColumns() {
    warnings.clear();
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    write(config + "/tidewm/config.wave", "engine = scroll\nscroll {\n tile_proportion = 0.94\n}\nanimations {\n preset = tide\n}\n");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "motion");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first()); QVERIFY(window);
    QTest::qWait(220);
    auto preview = findItem(window->contentItem(), "behaviorPreview"); QVERIFY(preview);
    auto viewport = findItem(preview, "behaviorPreviewViewport"); QVERIFY(viewport);
    auto frame = findItem(preview, "animatedPreviewWindow"); QVERIFY(frame);
    auto button = findItem(preview, "playBehaviorPreview"); QVERIFY(button);
    QCOMPARE(store.desktopValue("engine").toString(), "scroll");
    QCOMPARE(store.desktopValue("scroll.tile_proportion").toDouble(), .94);
    const auto rect = frame->mapRectToItem(viewport, frame->boundingRect());
    QVERIFY2(viewport->boundingRect().contains(rect.center()), "The animated window must be inside the clipped preview, including wide Scroll columns");
    auto click = [&] { QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, button->mapToScene(QPointF(button->width()/2, button->height()/2)).toPoint()); };
    for (int run = 0; run < 2; ++run) {
      click();
      QTRY_VERIFY_WITH_TIMEOUT(preview->property("playing").toBool(), 200);
      QVERIFY(frame->opacity() < .01); // A visible restart before the actual opening timing.
      QTRY_VERIFY_WITH_TIMEOUT(frame->opacity() > 0 && frame->opacity() < 1, 500);
      if (qEnvironmentVariableIsSet("SETTINGS_PREVIEW_CAPTURE"))
        QVERIFY(window->grabWindow().save(qEnvironmentVariable("SETTINGS_PREVIEW_CAPTURE") + "/wide-scroll-motion.png"));
      QTRY_VERIFY_WITH_TIMEOUT(!preview->property("playing").toBool(), 1000);
      QCOMPARE(frame->opacity(), 1.);
    }
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY(store.value("settings", "reduceMotion").toBool());
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void explicitPreviews_data() {
    QTest::addColumn<QString>("page");
    QTest::addColumn<bool>("reduceMotion");
    for (const auto &page : {"wallpaper", "motion", "workspaces", "notifications"})
      for (bool reduced : {false, true})
        QTest::newRow(qPrintable(QString(page) + (reduced ? "-reduced" : "-normal"))) << QString(page) << reduced;
  }
  void explicitPreviews() {
    QFETCH(QString, page);
    QFETCH(bool, reduceMotion);
    warnings.clear();
    write(config + "/abyssal/settings.json", reduceMotion ? R"({"reduceMotion":true})" : R"({"reduceMotion":false})");
    write(config + "/abyssal/wallpaper.json", R"({"transition":"fade","transitionDuration":0.8})");
    write(config + "/abyssal/notifications.json", R"({"toastDuration":1000,"osdPosition":"bottom"})");
    write(config + "/tidewm/config.wave", "engine = classic\nanimations {\n enabled = true\n open {\n duration = 800ms\n }\n workspace {\n enabled = true\n duration = 800ms\n style = slide-fade\n }\n}\n");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", page);
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first()); QVERIFY(window);
    window->resize(1180, 900);
    QTest::qWait(220);
    const bool behavior = page == "motion" || page == "workspaces";
    auto preview = findItem(window->contentItem(), behavior ? "behaviorPreview" : "inlinePreview"); QVERIFY(preview);
    auto button = findItem(preview, behavior ? "playBehaviorPreview" : "playInlinePreview"); QVERIFY(button);
    auto click = [&](QQuickItem *item) {
      const auto point = item->mapToScene(QPointF(item->width()/2, item->height()/2));
      QVERIFY2(window->contentItem()->boundingRect().contains(point), "Preview button must be on screen");
      QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, point.toPoint());
    };
    const int dirty = store.dirtyCount();
    click(button);
    QTRY_VERIFY_WITH_TIMEOUT(preview->property("playing").toBool(), 300);
    const char *progress = page == "notifications" ? "toastProgress" : "progress";
    QTRY_VERIFY_WITH_TIMEOUT(preview->property(progress).toDouble() > 0 && preview->property(progress).toDouble() < 1, 400);
    if (page == "notifications") {
      auto toast = findItem(preview, "notificationPreviewPopup"); QVERIFY(toast);
      QVERIFY(toast->isVisible()); QVERIFY(toast->opacity() > 0);
    } else if (page == "motion") {
      auto frame = findItem(preview, "animatedPreviewWindow"); QVERIFY(frame);
      QVERIFY(frame->opacity() > 0 && frame->opacity() < 1);
    } else if (page == "workspaces") {
      auto frame = findItem(preview, "incomingWorkspacePreview"); QVERIFY(frame);
      QVERIFY(frame->x() > 0 && frame->x() < frame->width());
    } else {
      auto frame = findItem(preview, "wallpaperPreviewFrame"); QVERIFY(frame);
      QVERIFY(frame->opacity() > 0 && frame->opacity() < 1);
    }
    if (reduceMotion && qEnvironmentVariableIsSet("SETTINGS_PREVIEW_CAPTURE")) {
      QTest::qWait(100);
      QVERIFY(window->grabWindow().save(qEnvironmentVariable("SETTINGS_PREVIEW_CAPTURE") + "/playing-" + page + ".png"));
    }
    QTRY_VERIFY_WITH_TIMEOUT(!preview->property("playing").toBool(), 2000);
    // A second click must restart visibly, including when the previous run ended.
    click(button);
    QTRY_VERIFY_WITH_TIMEOUT(preview->property(progress).toDouble() > 0 && preview->property(progress).toDouble() < 1, 400);
    if (page == "notifications") {
      auto osdButton = findItem(preview, "playOsdPreview"); QVERIFY(osdButton);
      click(osdButton);
      QTRY_VERIFY_WITH_TIMEOUT(preview->property("osdProgress").toDouble() > 0, 400);
      auto popup = findItem(preview, "osdPreviewPopup"); QVERIFY(popup); QVERIFY(popup->isVisible());
      QTRY_VERIFY_WITH_TIMEOUT(preview->property("volumeLevel").toDouble() > .2 && preview->property("volumeLevel").toDouble() < .7, 300);
      if (reduceMotion && qEnvironmentVariableIsSet("SETTINGS_PREVIEW_CAPTURE")) {
        QTest::qWait(150);
        QVERIFY(window->grabWindow().save(qEnvironmentVariable("SETTINGS_PREVIEW_CAPTURE") + "/playing-volume.png"));
      }
      QTRY_VERIFY_WITH_TIMEOUT(!preview->property("playing").toBool(), 2000);
      QVERIFY(!popup->isVisible());
      QVERIFY(!findItem(preview, "notificationPreviewPopup")->isVisible());
      store.setValue("notifications", "osdPosition", "top");
      click(osdButton);
      QTRY_VERIFY_WITH_TIMEOUT(popup->isVisible(), 300);
      QVERIFY(popup->y() < 30);
      store.undo();
    }
    QCOMPARE(store.dirtyCount(), dirty);
    QCOMPARE(store.value("settings", "reduceMotion").toBool(), reduceMotion);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void expandedPagesAndSearch() {
    warnings.clear();
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true,"textScale":1.5,"highContrast":true})");
    write(config + "/abyssal/layout.json", R"({"version":2,"monitors":{"*":{"panels":[{"edge":"top","items":["clock","spacer"]}]}}})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "home");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first()); QVERIFY(window);
    window->resize(QSize(860, 560));
    for (const auto &page : {"home", "presets", "fonts", "cursor", "displays", "sound", "defaults"}) {
      window->setProperty("page", page); QTest::qWait(30);
      QVERIFY2(warnings.isEmpty(), qPrintable(QString(page) + ": " + warnings.join('\n')));
    }
    window->setProperty("page", "panels"); QTest::qWait(30);
    auto widgets = findItem(window->contentItem(), "widgetEditor"); QVERIFY(widgets);
    widgets->setProperty("selected", 0); QTest::qWait(30);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    auto search = findItem(window->contentItem(), "globalSearch"); QVERIFY(search);
    search->forceActiveFocus(); search->setProperty("text", "padding"); QTest::qWait(100);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    QQmlExpression jump(QQmlEngine::contextForObject(window), window,
      "Navigation.jump({id:'desktop.gaps',page:'windows'})");
    jump.evaluate(); QVERIFY2(!jump.hasError(), qPrintable(jump.error().toString()));
    QTest::qWait(100); QCOMPARE(window->property("page").toString(), "windows");
    auto gap = findItem(window->contentItem(), "gaps"); QVERIFY(gap);
    QCOMPARE(gap->property("settingId").toString(), "desktop.gaps");
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void desktopControls() {
    warnings.clear();
    const auto path = config + "/tidewm/config.wave";
    if (!qEnvironmentVariableIsSet("SETTINGS_NESTED_CONFIG"))
      write(path, "# My desktop\nengine = classic\ngaps = 8\n");
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    if (!store.desktopEditable())
      QSKIP("wavefmt unavailable");
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "layout");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    QTest::qWait(300);
    auto card = findItem(window->contentItem(), "engine-scroll");
    QVERIFY(card);
    QTest::mouseClick(
        window, Qt::LeftButton, Qt::NoModifier,
        card->mapToScene(QPointF(card->width() / 2, card->height() / 2))
            .toPoint());
    QCOMPARE(store.desktopValue("engine").toString(), "scroll");
    auto column = findItem(window->contentItem(), "scroll.tile_proportion");
    QVERIFY(column);
    auto slider = findItem(column, "slider");
    QVERIFY(slider);
    slider->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_End);
    QCOMPARE(store.desktopValue("scroll.tile_proportion").toDouble(), 1.0);
    window->setProperty("page", "windows");
    QTest::qWait(200);
    auto gap = findItem(window->contentItem(), "gaps");
    QVERIFY(gap);
    auto gapSlider = findItem(gap, "slider");
    QVERIFY(gapSlider);
    gapSlider->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Right);
    QCOMPARE(store.desktopValue("gaps").toInt(), 9);
    auto border = findItem(window->contentItem(), "border.width");
    QVERIFY(border);
    auto borderSlider = findItem(border, "slider");
    QVERIFY(borderSlider);
    borderSlider->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Right);
    QCOMPARE(store.desktopValue("border.width").toInt(), 3);
    QFile before(path);
    QVERIFY(before.open(QIODevice::ReadOnly));
    QVERIFY(!before.readAll().contains("include"));
    before.close();
    auto save = findItem(window->contentItem(), "saveChanges");
    QVERIFY(save);
    QTest::mouseClick(
        window, Qt::LeftButton, Qt::NoModifier,
        save->mapToScene(QPointF(save->width() / 2, save->height() / 2))
            .toPoint());
    QCOMPARE(store.dirtyCount(), 0);
    QFile after(path);
    QVERIFY(after.open(QIODevice::ReadOnly));
    QVERIFY(after.readAll().contains("include \"abyssal-settings.wave\""));
    QTest::qWait(200);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void shortcutRecording() {
    warnings.clear();
    write(config + "/tidewm/config.wave", "bind Super+Q { close-window }\n");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "keybinds");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY(!engine.rootObjects().isEmpty());
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    QTest::qWait(100);
    auto recorder = findItem(window->contentItem(), "shortcutRecorder");
    QVERIFY(recorder);
    QTest::mouseClick(
        window, Qt::LeftButton, Qt::NoModifier,
        recorder
            ->mapToScene(QPointF(recorder->width() / 2, recorder->height() / 2))
            .toPoint());
    QVERIFY(recorder->property("recording").toBool());
    QTest::keyClick(window, Qt::Key_K, Qt::ControlModifier | Qt::ShiftModifier);
    QCOMPARE(recorder->property("chord").toString(), "Ctrl+Shift+K");
    QVERIFY(!recorder->property("recording").toBool());
    QCOMPARE(store.dirtyCount(), 0);
    auto actionButton = findItem(window->contentItem(), "shortcutActionButton");
    QVERIFY(actionButton);
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                     actionButton->mapToScene(actionButton->boundingRect().center()).toPoint());
    QTest::qWait(30);
    auto actionSearch = findItem(window->contentItem(), "shortcutActionSearch");
    QVERIFY(actionSearch);
    actionSearch->setProperty("text", "Close window");
    actionSearch->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Return);
    QTest::qWait(30);
    auto submit = findItem(window->contentItem(), "shortcutSubmit");
    QVERIFY(submit);
    QTest::mouseClick(
        window, Qt::LeftButton, Qt::NoModifier,
        submit->mapToScene(QPointF(submit->width() / 2, submit->height() / 2))
            .toPoint());
    QVERIFY(store.bindings().size() == 2);
    QVERIFY(store.dirtyCount() > 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void shortcutPicker_data() {
    QTest::addColumn<QSize>("size");
    QTest::addColumn<QString>("density");
    for (const auto size : {QSize(860, 560), QSize(1180, 780)})
      for (const auto density : {"compact", "normal", "roomy"})
        QTest::newRow(qPrintable(QString("%1-%2").arg(size.width()).arg(density)))
            << size << QString(density);
  }
  void shortcutPicker() {
    QFETCH(QSize, size);
    QFETCH(QString, density);
    warnings.clear();
    write(config + "/abyssal/settings.json",
          "{\"reduceMotion\":true,\"density\":\"" + density.toUtf8() + "\"}");
    write(config + "/tidewm/config.wave", "bind Super+Q { \"spawn:kitty --class custom\" }\n");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "keybinds");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(size);
    window->requestActivate();
    QTest::qWait(100);
    auto add = findItem(window->contentItem(), "newShortcutEditor");
    QVERIFY(add);
    auto click = [&](const QString &name) {
      auto item = findItem(window->contentItem(), name);
      QVERIFY2(item && item->isVisible(), qPrintable(name));
      QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                       item->mapToScene(item->boundingRect().center()).toPoint());
      QTest::qWait(20);
    };
    auto action = findItem(add, "shortcutActionButton");
    QVERIFY(action);
    auto open = [&] {
      QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                       action->mapToScene(action->boundingRect().center()).toPoint());
      QTest::qWait(20);
    };
    click("shortcutRecorder");
    QTest::keyClick(window, Qt::Key_F8, Qt::ControlModifier | Qt::ShiftModifier);
    QCOMPARE(add->property("chord").toString(), QString("Ctrl+Shift+F8"));
    open();
    auto body = findItem(window->contentItem(), "shortcutActionPickerBody");
    auto search = findItem(window->contentItem(), "shortcutActionSearch");
    auto list = findItem(window->contentItem(), "shortcutActionList");
    QVERIFY(body && search && list);
    const auto bounds = body->mapRectToScene(body->boundingRect());
    QVERIFY(bounds.left() >= 0 && bounds.right() <= window->width());
    QVERIFY(bounds.top() >= 0 && bounds.bottom() <= window->height());
    QVERIFY(list->property("contentHeight").toDouble() > list->height());
    if (const auto directory = qEnvironmentVariable("SETTINGS_SHORTCUT_CAPTURES"); !directory.isEmpty()) {
      QDir().mkpath(directory);
      QVERIFY(window->grabWindow().save(directory + "/actions-" + QString::number(size.width()) + "-" + density + ".png"));
    }
    search->setProperty("text", "focus right");
    QTRY_COMPARE(list->property("count").toInt(), 1);
    search->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Return);
    QCOMPARE(add->property("action").toString(), QString("focus-right"));
    QCOMPARE(store.dirtyCount(), 0);
    open();
    search->setProperty("text", "no action with this name");
    QTRY_COMPARE(list->property("count").toInt(), 0);
    click("shortcutType-bash");
    auto command = findItem(window->contentItem(), "shortcutBashCommand");
    auto accept = findItem(window->contentItem(), "shortcutActionAccept");
    QVERIFY(command && accept);
    QVERIFY(!accept->isEnabled());
    command->setProperty("text", "printf cancelled");
    click("shortcutActionCancel");
    QCOMPARE(add->property("action").toString(), QString("focus-right"));
    open();
    click("shortcutType-bash");
    const auto marker = qEnvironmentVariable("SETTINGS_SHORTCUT_MARKER", temp.path() + "/shortcut-output");
    const auto script = "value=\"O'Brien } # literal\"\nprintf '%s\\n' \"$value\" | cat > '" + marker + "'\nprintf '%s' '$HOME \\ literal' >> '" + marker + "'\n";
    command->setProperty("text", script);
    QVERIFY(accept->isEnabled());
    if (const auto directory = qEnvironmentVariable("SETTINGS_SHORTCUT_CAPTURES"); !directory.isEmpty()) {
      QDir().mkpath(directory);
      QVERIFY(window->grabWindow().save(directory + "/bash-" + QString::number(size.width()) + "-" + density + ".png"));
    }
    click("shortcutActionAccept");
    QCOMPARE(store.shortcutShellCommand(add->property("action").toString()), script);
    QCOMPARE(store.dirtyCount(), 0);
    auto submit = findItem(add, "shortcutSubmit");
    QVERIFY(submit && submit->isEnabled());
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                     submit->mapToScene(submit->boundingRect().center()).toPoint());
    QCOMPARE(store.bindings().size(), 2);
    auto saved = store.bindings().last().toMap()["action"].toString();
    QCOMPARE(store.shortcutShellCommand(saved), script);
    QVERIFY(!QFileInfo::exists(marker));
    QVERIFY2(store.apply(), qPrintable(store.message()));
    QVERIFY(!QFileInfo::exists(marker));
    open();
    QCOMPARE(command->property("text").toString(), script);
    click("shortcutActionCancel");
    if (const auto fixture = qEnvironmentVariable("SETTINGS_SHORTCUT_FIXTURE"); !fixture.isEmpty())
      write(fixture, QJsonDocument(QJsonObject{{"action", saved}, {"marker", marker},
          {"expected", "O'Brien } # literal\n$HOME \\ literal"}}).toJson());
    // An arbitrary application command is retained as an editable raw action.
    auto existing = store.bindings().first().toMap()["action"].toString();
    QCOMPARE(existing, QString("spawn:kitty --class custom"));
    auto picker = window->findChild<QObject *>("shortcutActionPicker");
    QVERIFY(picker);
    QVERIFY(QMetaObject::invokeMethod(picker, "edit", Q_ARG(QVariant, existing), Q_ARG(QVariant, "Super+Q")));
    auto raw = findItem(window->contentItem(), "shortcutRawAction");
    QVERIFY(raw);
    QCOMPARE(raw->property("text").toString(), existing);
    raw->setProperty("text", "workspace:7");
    click("shortcutActionCancel");
    QCOMPARE(store.bindings().first().toMap()["action"].toString(), existing);
    QVariantList applications;
    for (int i = 0; i < 250; ++i)
      applications << QVariantMap{{"value", "spawn:test-app " + QString::number(i)},
          {"label", "Test app " + QString::number(i)}, {"category", "apps"}};
    picker->setProperty("actions", applications);
    QVERIFY(QMetaObject::invokeMethod(picker, "edit", Q_ARG(QVariant, ""), Q_ARG(QVariant, "Super+Q")));
    click("shortcutType-apps");
    QTRY_COMPARE(list->property("count").toInt(), 250);
    QVERIFY(list->property("contentHeight").toDouble() > list->height());
    search->setProperty("text", "Test app 249");
    QTRY_COMPARE(list->property("count").toInt(), 1);
    search->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Return);
    QCOMPARE(picker->property("selectedAction").toString(), QString("spawn:test-app 249"));
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void panelEditsTargetVisibleDisplay() {
    warnings.clear();
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    write(config + "/abyssal/wallpaper.json", R"({"screens":{"Test.Display":{}}})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    const auto outputs = store.outputs();
    QVERIFY(!outputs.isEmpty());
    QVariantMap monitors;
    const QVariantMap panel{{"edge", "top"}, {"size", 32}, {"look", "glass"},
                            {"floating", false}, {"items", QVariantList{QVariantMap{{"id", "clock"}, {"date", true}}}}};
    for (const auto &output : outputs)
      monitors[output] = QVariantMap{{"panels", QVariantList{panel}}};
    auto defaults = panel;
    defaults["size"] = 44;
    monitors["*"] = QVariantMap{{"panels", QVariantList{defaults}}};
    store.setValue("layout", "version", 2);
    store.setValue("layout", "monitors", monitors);
    QVERIFY(store.apply());
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "panels");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(1180, 1400);
    QTest::qWait(100);
    auto page = findItem(window->contentItem(), "panelsPage");
    QVERIFY(page);
    const auto output = page->property("output").toString();
    QVERIFY2(outputs.contains(output), qPrintable("Editing " + output));
    auto field = findItem(window->contentItem(), "panelThickness");
    QVERIFY(field);
    auto slider = findItem(field, "slider");
    QVERIFY(slider);
    slider->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Right);
    auto surface = findItem(window->contentItem(), "panelSurface");
    QVERIFY(surface);
    auto choice = findItem(surface, "choice");
    QVERIFY(choice);
    choice->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Down);
    const auto edited = store.value("layout", "monitors").toMap();
    const auto changedPanel = edited[output].toMap()["panels"].toList()[0].toMap();
    QCOMPARE(changedPanel["size"].toInt(), 33);
    QCOMPARE(changedPanel["look"].toString(), QString("solid"));
    QCOMPARE(changedPanel["items"].toList()[0].toMap()["date"].toBool(), true);
    QCOMPARE(edited["*"].toMap()["panels"].toList()[0].toMap()["size"].toInt(), 44);
    auto save = findItem(window->contentItem(), "saveChanges");
    QVERIFY(save);
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                     save->mapToScene(save->boundingRect().center()).toPoint());
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void panelControlsPreserveWidgetSettings() {
    warnings.clear();
    write(
        config + "/abyssal/layout.json",
        R"({"version":2,"future":42,"monitors":{"*":{"panels":[{"edge":"top","size":44,"extra":42,"items":[{"id":"clock","date":true}]}]},"Display.with.dots":{"panels":[],"future":7}}})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "panels");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY(!engine.rootObjects().isEmpty());
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    QTest::qWait(100);
    auto page = findItem(window->contentItem(), "panelsPage");
    QVERIFY(page);
    // This test intentionally edits defaults; connected displays are the
    // normal initial target, including ones inheriting those defaults.
    if (!store.outputs().isEmpty())
      QVERIFY(store.outputs().contains(page->property("output").toString()));
    QVERIFY(QMetaObject::invokeMethod(page, "selectOutput", Q_ARG(QVariant, "*")));
    auto add = findItem(window->contentItem(), "addPanel");
    QVERIFY(add);
    QTest::mouseClick(
        window, Qt::LeftButton, Qt::NoModifier,
        add->mapToScene(QPointF(add->width() / 2, add->height() / 2))
            .toPoint());
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    auto all = store.value("layout", "monitors").toMap();
    QVERIFY2(all["*"].toMap()["panels"].toList().size() == 2,
             qPrintable(store.text("layout") + store.message()));
    auto field = findItem(window->contentItem(), "panelThickness");
    QVERIFY(field);
    auto slider = findItem(field, "slider");
    QVERIFY(slider);
    slider->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Right);
    all = store.value("layout", "monitors").toMap();
    const auto panels = all["*"].toMap()["panels"].toList();
    QCOMPARE(panels[0].toMap()["edge"].toString(), QString("top"));
    QCOMPARE(panels[1].toMap()["edge"].toString(), QString("bottom"));
    QCOMPARE(panels[1].toMap()["size"].toInt(), 37);
    QCOMPARE(panels[0].toMap()["extra"].toInt(), 42);
    QCOMPARE(panels[0].toMap()["items"].toList()[0].toMap()["date"].toBool(),
             true);
    QCOMPARE(all["Display.with.dots"].toMap()["future"].toInt(), 7);
    QCOMPARE(store.value("layout", "future").toInt(), 42);
    QVERIFY(QMetaObject::invokeMethod(page, "selectOutput", Q_ARG(QVariant, "Display.with.dots")));
    QCOMPARE(page->property("panelIndex").toInt(), 0);
    QCOMPARE(page->property("panels").toList().size(), 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
  void appearanceControls() {
    warnings.clear();
    write(config + "/abyssal/appearance.json", R"({"theme":"abyssal-tide"})");
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "appLook");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    QTest::qWait(100);
    auto snow = findItem(window->contentItem(), "snow");
    QVERIFY(snow);
    auto slider = findItem(snow, "slider");
    QVERIFY(slider);
    slider->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Home);
    QCOMPARE(store.value("settings", "snow").toInt(), 0);
    QTest::keyClick(window, Qt::Key_End);
    QCOMPARE(store.value("settings", "snow").toInt(), 100);
    auto drift = findItem(window->contentItem(), "drift");
    QVERIFY(drift);
    auto toggle = findItem(drift, "switch");
    QVERIFY(toggle);
    toggle->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QCOMPARE(store.value("settings", "drift").toBool(), false);
    QQmlExpression base(qmlContext(window), window, "Theme.base");
    auto original = base.evaluate().value<QColor>();
    QVERIFY(original.isValid());
    store.setValue("appearance", "theme", "kelp-forest");
    QTest::qWait(100);
    QCOMPARE(base.evaluate().value<QColor>(), QColor("#0a1916"));
    QVERIFY(base.evaluate().value<QColor>() != original);
    store.reload();
    QTest::qWait(100);
    QCOMPARE(base.evaluate().value<QColor>(), original);
    QCOMPARE(store.value("settings", "snow", 80).toInt(), 80);
    QCOMPARE(store.dirtyCount(), 0);
    auto density = findItem(window->contentItem(), "density");
    QVERIFY(density);
    auto choice = findItem(density, "choice");
    QVERIFY(choice);
    choice->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Down);
    QCOMPARE(store.value("settings", "density").toString(), "roomy");
    window->setProperty("page", "notifications");
    QTest::qWait(100);
    auto maximum = findItem(window->contentItem(), "maxToasts");
    QVERIFY(maximum);
    auto stepper = findItem(maximum, "stepper");
    QVERIFY(stepper);
    stepper->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Up);
    QCOMPARE(store.value("notifications", "maxToasts").toInt(), 6);
    store.reload();
    QTest::qWait(100);
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    window->hide();
  }
};
UiTest *UiTest::current = nullptr;
QTEST_MAIN(UiTest)
#include "ui_test.moc"
