#include "timer.h"

#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
#include <sailfishapp.h>
#include <memory>

int main(int argc, char **argv)
{
    std::unique_ptr<QGuiApplication> app(SailfishApp::application(argc, argv));
    app->setOrganizationName(QStringLiteral("org.mytimer"));
    app->setApplicationName(QStringLiteral("MyTimer"));
    Timer timer;
    std::unique_ptr<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty(QStringLiteral("intervalTimer"), &timer);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/Main.qml")));
    if (view->status() == QQuickView::Error)
        return 1;
    view->show();
    return app->exec();
}
