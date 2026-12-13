#pragma once

#include "session.h"
#include <QElapsedTimer>
#include <QObject>
#include <QSettings>
#include <QTimer>
#include <QVariantMap>

class Timer : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap setup READ setup NOTIFY setupChanged)
    Q_PROPERTY(bool active READ active NOTIFY stateChanged)
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    Q_PROPERTY(bool paused READ paused NOTIFY stateChanged)
    Q_PROPERTY(int sessionId READ sessionId NOTIFY stateChanged)
    Q_PROPERTY(int phase READ phase NOTIFY stateChanged)
    Q_PROPERTY(int round READ round NOTIFY stateChanged)
    Q_PROPERTY(int remaining READ remaining NOTIFY stateChanged)

public:
    explicit Timer(QObject *parent = nullptr);
    QVariantMap setup() const;
    bool active() const { return running() || paused(); }
    bool running() const { return session_.running(); }
    bool paused() const { return session_.paused(); }
    int sessionId() const { return sessionId_; }
    int phase() const { return session_.phase(); }
    int round() const { return session_.round(); }
    int remaining() const;
    Q_INVOKABLE bool saveSetup(int prep, int work, int rounds, int rest, int firstCue, int secondCue);
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void endSession(int expectedSession);

signals:
    void setupChanged();
    void stateChanged();
    void cue(int sound);

private:
    void refresh(Session::Cue sound);

    Setup setup_;
    QSettings settings_;
    QElapsedTimer clock_;
    QTimer ticker_;
    Session session_;
    int sessionId_ = 0;
};
