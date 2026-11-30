#include "../src/ConfigStore.h"
#include "../src/WaveSettings.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QColor>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QtTest>
#include <algorithm>
#include <functional>

class DepthTest : public QObject {
  Q_OBJECT
  QTemporaryDir temp;
  QString config;
  static QStringList warnings;
  static void messages(QtMsgType type, const QMessageLogContext &, const QString &message) {
    if (type == QtWarningMsg) warnings << message;
  }
  static QQuickItem *find(QQuickItem *item, const QString &name) {
    if (!item) return nullptr;
    if (item->objectName() == name) return item;
    for (auto child : item->childItems())
      if (auto result = find(child, name)) return result;
    return nullptr;
  }
  static QByteArray read(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) return {};
    return file.readAll();
  }
  static void write(const QString &path, QByteArray text) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly));
    QCOMPARE(file.write(text), text.size());
  }
  QString image() {
    const auto path = temp.path() + "/Ocean # {{night}} \"海\" \\ shot.png";
    QImage picture(240, 100, QImage::Format_ARGB32);
    picture.fill(QColor("#368c9b"));
    if (!picture.save(path)) return {};
    return path;
  }
private slots:
  void initTestCase() {
    QVERIFY(temp.isValid());
    config = temp.path() + "/config";
    qputenv("XDG_CONFIG_HOME", config.toUtf8());
    qputenv("XDG_STATE_HOME", (temp.path() + "/state").toUtf8());
    qputenv("PATH", (QDir::homePath() + "/.local/bin:" + qEnvironmentVariable("PATH")).toUtf8());
    QQuickStyle::setStyle("Basic");
    qInstallMessageHandler(messages);
  }
  void cleanupTestCase() { qInstallMessageHandler(nullptr); }
  void init() {
    QDir(config).removeRecursively();
    write(config + "/abyssal/settings.json", R"({"reduceMotion":true})");
    write(config + "/tidewm/config.wave", "# Keep this comment\nengine = scroll\ndepth {\n    enabled = false\n    custom_future_key = keep\n}\n");
    warnings.clear();
  }
  void quotedPathDraftSaveAndUndo() {
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    if (!store.desktopEditable()) QSKIP("wavefmt unavailable");
    const auto path = image();
    QVERIFY(!path.isEmpty());
    const auto original = read(config + "/tidewm/config.wave");
    QVERIFY(store.setDesktopValue("depth.background", QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded)));
    QCOMPARE(store.desktopValue("depth.background").toString(), path);
    QCOMPARE(store.desktopImageUrl("depth.background").toLocalFile(), path);
    QCOMPARE(store.savedDesktopValue("depth.background", "none").toString(), "none");
    QCOMPARE(read(config + "/tidewm/config.wave"), original);
    QVERIFY(store.settingModified("desktop.depth.background"));
    const auto hits = store.findSettings("sleep");
    QVERIFY(std::any_of(hits.cbegin(), hits.cend(), [](const QVariant &hit) {
      return hit.toMap()["id"] == "desktop.depth.background";
    }));
    store.undo();
    QCOMPARE(store.desktopValue("depth.background", "none").toString(), "none");
    store.redo();
    QCOMPARE(store.desktopValue("depth.background").toString(), path);
    QVERIFY(store.setDesktopValue("depth.enabled", true));
    QVERIFY(store.setDesktopValue("depth.background_fit", "contain"));
    QVERIFY(store.setDesktopValue("depth.show_title", false));
    QVERIFY(store.setDesktopValue("depth.sink_after_ms", 12500));
    QVERIFY(store.setDesktopValue("depth.tier_interval_ms", 30000));
    QVERIFY(store.apply());
    const auto saved = read(config + "/tidewm/config.wave");
    QVERIFY(saved.contains("# Keep this comment"));
    QVERIFY(saved.contains("custom_future_key = keep"));
    QVERIFY(saved.contains("sink_after_ms = 12500ms"));
    store.reload();
    QCOMPARE(store.savedDesktopValue("depth.background").toString(), path);
    QCOMPARE(store.desktopValue("depth.background").toString(), path);
    QVERIFY(store.setDesktopValue("depth.background", "none"));
    QCOMPARE(store.desktopValue("depth.background").toString(), "none");
    QVERIFY(store.desktopImageUrl("depth.background").isEmpty());
    QVERIFY(store.revertSetting("desktop.depth.background"));
    QCOMPARE(store.desktopValue("depth.background").toString(), path);
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
  }
  void invalidPathsAndTimingDoNotChangeDrafts() {
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    if (!store.desktopEditable()) QSKIP("wavefmt unavailable");
    for (const auto &value : QVariantList{QString("/tmp/a\nspawn = bad.png"),
        QString("https://example.com/image.png"), QString("a\r.png"),
        QString(5000, 'x'), 17, true})
      QVERIFY(!store.setDesktopValue("depth.background", value));
    QVERIFY(!store.setDesktopValue("depth.max_tier", 0));
    QVERIFY(!store.setDesktopValue("depth.max_tier", 9));
    QVERIFY(!store.setDesktopValue("depth.background_fit", "stretch"));
    QVERIFY(!store.setDesktopValue("depth.tier_interval_ms", 0));
    QCOMPARE(store.dirtyCount(), 0);
    QVERIFY(store.setDesktopValue("depth.background", "not-here.png"));
    QVERIFY(store.desktopImageUrl("depth.background").isEmpty());
    QVERIFY(store.desktopImageUrl("unsupported").isEmpty());
    store.reload();
    const auto path = image();
    const auto relative = QDir(config + "/tidewm").relativeFilePath(path);
    QVERIFY(store.setDesktopValue("depth.background", relative));
    QCOMPARE(QFileInfo(store.desktopImageUrl("depth.background").toLocalFile()).canonicalFilePath(), QFileInfo(path).canonicalFilePath());
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
  }
  void controls_data() {
    QTest::addColumn<QString>("density");
    QTest::addColumn<QSize>("size");
    for (const auto &density : {"compact", "normal", "roomy"})
      for (const auto &size : {QSize(860, 560), QSize(1440, 1000)})
        QTest::newRow(qPrintable(QString("%1-%2").arg(density).arg(size.width()))) << QString(density) << size;
  }
  void controls() {
    QFETCH(QString, density);
    QFETCH(QSize, size);
    write(config + "/abyssal/settings.json", QString("{\"reduceMotion\":true,\"density\":\"%1\",\"textScale\":1.35}").arg(density).toUtf8());
    ConfigStore store(SETTINGS_SOURCE_ROOT);
    if (!store.desktopEditable()) QSKIP("wavefmt unavailable");
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Store", &store);
    engine.rootContext()->setContextProperty("initialPage", "windows");
    engine.load(QUrl("qrc:/qml/Main.qml"));
    QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window);
    window->resize(size);
    QTest::qWait(100);
    auto group = find(window->contentItem(), "depthSettings");
    QVERIFY(group);
    QVERIFY(group->isVisible());
    auto enabled = find(find(group, "depth.enabled"), "switch");
    QVERIFY(enabled);
    enabled->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QCOMPARE(store.desktopValue("depth.enabled").toBool(), true);
    auto viewport = enabled->parentItem();
    while (viewport && viewport->metaObject()->indexOfProperty("contentY") < 0)
      viewport = viewport->parentItem();
    QVERIFY(viewport);
    QTRY_VERIFY(enabled->mapRectToItem(viewport, enabled->boundingRect()).top() >= 0 &&
        enabled->mapRectToItem(viewport, enabled->boundingRect()).bottom() <= viewport->height());
    const auto path = image();
    QVariant accepted;
    QVERIFY(QMetaObject::invokeMethod(group, "chooseBackground", Q_RETURN_ARG(QVariant, accepted),
        Q_ARG(QVariant, QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded))));
    QVERIFY(accepted.toBool());
    auto preview = find(group, "depthPreviewImage");
    QVERIFY(preview);
    QTRY_COMPARE(preview->property("status").toInt(), 1); // Image.Ready
    QCOMPARE(preview->property("source").toUrl().toLocalFile(), path);
    auto fit = find(find(group, "depth.background_fit"), "choice");
    QVERIFY(fit);
    fit->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_End);
    QCOMPARE(store.desktopValue("depth.background_fit").toString(), "contain");
    auto title = find(find(group, "depth.show_title"), "switch");
    QVERIFY(title);
    title->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QCOMPARE(group->property("showTitle").toBool(), false);
    group->setProperty("timingExpanded", true);
    QTest::qWait(30);
    auto time = find(find(group, "depth.sink_after_ms"), "realValue");
    QVERIFY(time);
    time->setProperty("text", "12.5");
    QVERIFY(QMetaObject::invokeMethod(time, "editingFinished"));
    QCOMPARE(store.desktopValue("depth.sink_after_ms").toInt(), 12500);
    auto clear = find(group, "clearDepthBackground");
    QVERIFY(clear);
    clear->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Space);
    QCOMPARE(store.desktopValue("depth.background").toString(), "none");
    store.undo();
    QCOMPARE(store.desktopValue("depth.background").toString(), path);
    QTRY_COMPARE(preview->property("status").toInt(), 1);
    QVERIFY(!read(config + "/tidewm/config.wave").contains("background ="));
    // All controls remain horizontally inside the page at large text/densities.
    std::function<void(QQuickItem *)> bounds = [&](QQuickItem *item) {
      if (item->isVisible() && (item->objectName() == "choice" || item->objectName() == "realValue" || item->objectName().contains("DepthBackground"))) {
        const auto rect = item->mapRectToScene(item->boundingRect());
        QVERIFY2(rect.left() >= -0.5 && rect.right() <= window->width() + .5, qPrintable(item->objectName()));
      }
      for (auto child : item->childItems()) bounds(child);
    };
    bounds(group);
    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    const auto capture = qEnvironmentVariable("SETTINGS_DEPTH_CAPTURE_DIR");
    if (!capture.isEmpty()) {
      QDir().mkpath(capture);
      group->setProperty("timingExpanded", false);
      store.setDesktopValue("depth.show_title", true);
      engine.rootContext()->setContextProperty("depthCaptureGroup", group);
      QQmlExpression reveal(qmlContext(group), group, "Navigation.reveal(depthCaptureGroup)");
      reveal.evaluate();
      QVERIFY2(!reveal.hasError(), qPrintable(reveal.error().toString()));
      QTest::qWait(100);
      window->grabWindow().save(capture + "/depth-" + density + "-" + QString::number(size.width()) + ".png");
    }
    window->hide();
  }
};
QStringList DepthTest::warnings;
QTEST_MAIN(DepthTest)
#include "depth_test.moc"
