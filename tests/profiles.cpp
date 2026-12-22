#include "../src/timer.h"
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <cassert>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("org.mytimer"));
    app.setApplicationName(QStringLiteral("MyTimer"));
    const auto action = app.arguments().at(1);
    QTemporaryDir blocked;
    if (action == "retry" || action == "recover") {
        assert(blocked.isValid());
        qputenv("XDG_CONFIG_HOME", blocked.path().toUtf8());
        assert(QDir(blocked.path()).mkdir("org.mytimer"));
        QFile blocker(blocked.filePath("org.mytimer/MyTimer"));
        assert(blocker.open(QIODevice::WriteOnly));
    }
    Timer timer;
    const QString name = QStringLiteral("Sparring");
    if (action == "retry") {
        assert(!timer.profileSaveStorageError());
        assert(!timer.saveProfile(name, timer.setup(), false));
        assert(timer.storageError());
        assert(timer.profileSaveStorageError());
        assert(timer.profileNames().isEmpty());
        auto draft = timer.setup();
        draft["rounds"] = 42;
        assert(timer.saveSetup(draft));
        assert(timer.storageError());
        assert(!timer.profileSaveStorageError());
        assert(QFile::remove(blocked.filePath("org.mytimer/MyTimer")));
        assert(timer.saveSetup(draft));
        assert(!timer.storageError());
        assert(timer.saveProfile(name, draft, false));
        assert(!timer.storageError());
    } else if (action == "recover") {
        const auto directory = blocked.filePath("org.mytimer/MyTimer");
        assert(QFile::remove(directory));
        assert(QDir().mkpath(directory));
        assert(QFile::copy(app.arguments().at(2), directory + "/settings.conf"));
        auto draft = timer.setup();
        draft["rounds"] = 42;
        timer.saveSetup(draft);
        Timer reopened;
        assert(reopened.loadProfile(name));
        assert(reopened.setup().value("rounds").toInt() == 7);
    } else if (action == "save") {
        auto setup = timer.setup();
        setup["rounds"] = 7;
        assert(timer.saveProfile(name, setup, false));
    } else if (action == "restore" || action == "migrate") {
        assert(timer.selectedProfile() == name);
        assert(timer.setup().value("rounds").toInt() == 7);
        if (action == "migrate")
            return 0;
        assert(timer.loadProfile(name));
        assert(timer.setup().value("rounds").toInt() == 7);
        assert(timer.removeProfile(name));
    } else {
        assert(action == "deleted");
        assert(timer.profileNames().isEmpty());
        assert(timer.selectedProfile().isEmpty());
    }
}
