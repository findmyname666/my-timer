#pragma once

#include "session.h"
#include <QElapsedTimer>
#include <QObject>
#include <QTimer>
#include <QStringList>
#include <QVariantMap>

class Timer : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap setup READ setup NOTIFY setupChanged)
    Q_PROPERTY(QStringList profileNames READ profileNames NOTIFY profilesChanged)
    Q_PROPERTY(QString selectedProfile READ selectedProfile NOTIFY profilesChanged)
    Q_PROPERTY(bool storageError READ storageError NOTIFY storageErrorChanged)
    Q_PROPERTY(QString storageErrorMessage READ storageErrorMessage NOTIFY storageErrorChanged)
    Q_PROPERTY(bool profileSaveStorageError READ profileSaveStorageError NOTIFY storageErrorChanged)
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
    QStringList profileNames() const { return profiles_.keys(); }
    QString selectedProfile() const { return selectedProfile_; }
    bool storageError() const { return storageError_ != StorageError::NoError; }
    QString storageErrorMessage() const;
    bool profileSaveStorageError() const { return profileSaveStorageError_; }
    bool active() const { return running() || paused(); }
    bool running() const { return session_.running(); }
    bool paused() const { return session_.paused(); }
    int sessionId() const { return sessionId_; }
    int phase() const { return session_.phase(); }
    int round() const { return session_.round(); }
    int remaining() const;
    Q_INVOKABLE bool saveSetup(const QVariantMap &values);
    Q_INVOKABLE bool saveProfile(const QString &name, const QVariantMap &values, bool update);
    Q_INVOKABLE bool loadProfile(const QString &name);
    Q_INVOKABLE bool removeProfile(const QString &name);
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void endSession(int expectedSession);

signals:
    void setupChanged();
    void profilesChanged();
    void storageErrorChanged();
    void stateChanged();
    void cue(int sound);

private:
    enum class StorageError { NoError, Unavailable, ReloadRequired };

    void refresh(Sound sound);
    void restoreSettings();
    void restoreState(const QVariantMap &state);
    bool persist(const QVariantMap &setup, const QVariantMap &profiles, const QString &selectedProfile,
                 bool savingProfile = false);
    void setStorageError(StorageError error, bool savingProfile = false);

    Setup setup_;
    QVariantMap profiles_;
    QString selectedProfile_;
    QVariant storedState_;
    StorageError storageError_ = StorageError::NoError;
    bool profileSaveStorageError_ = false;
    bool draftNeedsSave_ = false;
    QElapsedTimer clock_;
    QTimer ticker_;
    Session session_;
    int sessionId_ = 0;
};
