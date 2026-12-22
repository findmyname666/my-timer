#include "timer.h"

#include <QDir>
#include <QSettings>
#include <QStandardPaths>

namespace {
const auto timerStateKey = QStringLiteral("timerState");

QString settingsPath()
{
    const auto directory = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    return directory.isEmpty() ? QString() : QDir(directory).filePath(QStringLiteral("settings.conf"));
}

QVariantMap encodeSetup(const Setup &setup)
{
    QVariantList cues;
    for (const auto &cue : setup.cues) {
        cues.append(QVariantMap {{QStringLiteral("percent"), cue.percent},
                                 {QStringLiteral("sound"), int(cue.sound)}});
    }
    return {{QStringLiteral("prep"), setup.prep}, {QStringLiteral("work"), setup.work},
            {QStringLiteral("rounds"), setup.rounds}, {QStringLiteral("rest"), setup.rest},
            {QStringLiteral("startSound"), int(setup.startSound)},
            {QStringLiteral("endSound"), int(setup.endSound)},
            {QStringLiteral("cues"), cues}};
}

bool decodeSetup(const QVariantMap &values, Setup &setup)
{
    const auto number = [](const QVariantMap &map, const char *key) {
        bool ok = false;
        const int value = map.value(QString::fromLatin1(key)).toInt(&ok);
        return ok ? value : -1;
    };
    const auto cues = values.value(QStringLiteral("cues"));
    if (cues.type() != QVariant::List || cues.toList().size() > 99)
        return false;
    Setup draft {number(values, "prep"), number(values, "work"), number(values, "rounds"),
                 number(values, "rest"), Sound(number(values, "startSound")),
                 Sound(number(values, "endSound")), {}};
    for (const auto &value : cues.toList()) {
        const auto cue = value.toMap();
        draft.cues.push_back({number(cue, "percent"), Sound(number(cue, "sound"))});
    }
    if (!draft.valid())
        return false;
    setup = draft;
    return true;
}
}

Timer::Timer(QObject *parent) : QObject(parent)
{
    restoreSettings();
    clock_.start();
    ticker_.setSingleShot(true);
    ticker_.setTimerType(Qt::PreciseTimer);
    connect(&ticker_, &QTimer::timeout, this, [this] {
        refresh(session_.update(clock_.elapsed()));
    });
}

void Timer::restoreSettings()
{
    const auto path = settingsPath();
    if (path.isEmpty()) {
        setStorageError(StorageError::Unavailable);
        return;
    }
    const QSettings settings(path, QSettings::NativeFormat);
    const auto state = settings.value(timerStateKey);
    if (settings.status() != QSettings::NoError) {
        setStorageError(StorageError::Unavailable);
        return;
    }
    if (state.isValid()) {
        storedState_ = state;
        restoreState(state.toMap());
        return;
    }

    // The old default location may be readable when upgrading outside Sailjail.
    const QSettings legacy;
    const auto legacyState = legacy.value(timerStateKey);
    if (legacyState.isValid()) {
        restoreState(legacyState.toMap());
    } else {
        bool found = false;
        const auto read = [&legacy, &found](const char *key, int fallback) {
            const auto stored = legacy.value(QString::fromLatin1(key));
            found = found || stored.isValid();
            bool ok = false;
            const int value = stored.toInt(&ok);
            return ok ? value : fallback;
        };
        const Setup saved {read("prep", 15), read("work", 300), read("rounds", 30),
                           read("rest", 30), Sound::SingleGong, Sound::TripleGong,
                           {{read("firstCue", 50), Sound::DeskBell},
                            {read("secondCue", 80), Sound::DoubleBell}}};
        if (!found || !saved.valid())
            return;
        setup_ = saved;
    }
    draftNeedsSave_ = true;
    persist(setup(), profiles_, selectedProfile_);
}

void Timer::restoreState(const QVariantMap &state)
{
    decodeSetup(state.value(QStringLiteral("setup")).toMap(), setup_);
    const auto savedProfiles = state.value(QStringLiteral("profiles")).toMap();
    for (auto it = savedProfiles.cbegin(); it != savedProfiles.cend(); ++it) {
        Setup profile;
        if (decodeSetup(it.value().toMap(), profile))
            profiles_.insert(it.key(), encodeSetup(profile));
    }
    const auto selected = state.value(QStringLiteral("selectedProfile")).toString();
    if (profiles_.contains(selected))
        selectedProfile_ = selected;
}

QVariantMap Timer::setup() const
{
    return encodeSetup(setup_);
}

int Timer::remaining() const
{
    return int((session_.remaining(clock_.elapsed()) + 999) / 1000);
}

QString Timer::storageErrorMessage() const
{
    switch (storageError_) {
    case StorageError::Unavailable:
        return tr("Could not access timer settings. Try again.");
    case StorageError::ReloadRequired:
        return tr("Reopen My Timer to load the saved settings before saving again.");
    case StorageError::NoError:
        return {};
    }
    return {};
}

bool Timer::persist(const QVariantMap &setup, const QVariantMap &profiles, const QString &selectedProfile,
                    bool savingProfile)
{
    const auto path = settingsPath();
    if (path.isEmpty()) {
        setStorageError(StorageError::Unavailable, savingProfile);
        return false;
    }

    // Each attempt needs a fresh QSettings because status() retains the first error.
    QSettings settings(path, QSettings::NativeFormat);
    const auto previous = settings.value(timerStateKey);
    if (settings.status() != QSettings::NoError) {
        setStorageError(StorageError::Unavailable, savingProfile);
        return false;
    }
    // A settings file that becomes readable after startup can contain other profiles.
    if (previous != storedState_) {
        setStorageError(StorageError::ReloadRequired, savingProfile);
        return false;
    }
    const QVariantMap state {{QStringLiteral("setup"), setup},
                             {QStringLiteral("profiles"), profiles},
                             {QStringLiteral("selectedProfile"), selectedProfile}};
    settings.setValue(timerStateKey, state);
    settings.sync();
    if (settings.status() != QSettings::NoError) {
        // QSettings can retry pending writes when it is destroyed.
        if (previous.isValid())
            settings.setValue(timerStateKey, previous);
        else
            settings.remove(timerStateKey);
        setStorageError(StorageError::Unavailable, savingProfile);
        return false;
    }
    storedState_ = state;
    draftNeedsSave_ = false;
    setStorageError(StorageError::NoError);
    return true;
}

void Timer::setStorageError(StorageError error, bool savingProfile)
{
    if (storageError_ != error || profileSaveStorageError_ != savingProfile) {
        storageError_ = error;
        profileSaveStorageError_ = savingProfile;
        emit storageErrorChanged();
    }
}

bool Timer::saveSetup(const QVariantMap &values)
{
    Setup draft;
    if (active() || !decodeSetup(values, draft))
        return false;
    const auto valuesToSave = encodeSetup(draft);
    const bool changed = setup() != valuesToSave;
    if (changed) {
        setup_ = draft;
        draftNeedsSave_ = true;
    }
    if (draftNeedsSave_)
        persist(valuesToSave, profiles_, selectedProfile_);
    if (changed)
        emit setupChanged();
    return true;
}

bool Timer::saveProfile(const QString &name, const QVariantMap &values, bool update)
{
    const auto title = name.trimmed();
    Setup draft;
    if (active() || title.isEmpty() || title.size() > 60 || profiles_.contains(title) != update
            || (update && title != selectedProfile_) || !decodeSetup(values, draft))
        return false;
    auto profiles = profiles_;
    const auto valuesToSave = encodeSetup(draft);
    profiles.insert(title, valuesToSave);
    if (!persist(valuesToSave, profiles, title, true))
        return false;
    setup_ = draft;
    profiles_ = profiles;
    selectedProfile_ = title;
    emit setupChanged();
    emit profilesChanged();
    return true;
}

bool Timer::loadProfile(const QString &name)
{
    const auto values = profiles_.value(name).toMap();
    Setup draft;
    if (active() || !decodeSetup(values, draft) || !persist(values, profiles_, name))
        return false;
    setup_ = draft;
    selectedProfile_ = name;
    emit setupChanged();
    emit profilesChanged();
    return true;
}

bool Timer::removeProfile(const QString &name)
{
    if (active() || !profiles_.contains(name))
        return false;
    auto profiles = profiles_;
    profiles.remove(name);
    const auto selected = selectedProfile_ == name ? QString() : selectedProfile_;
    if (!persist(setup(), profiles, selected))
        return false;
    profiles_ = profiles;
    selectedProfile_ = selected;
    emit profilesChanged();
    return true;
}

void Timer::toggle()
{
    const auto now = clock_.elapsed();
    if (running()) {
        refresh(session_.pause(now));
        return;
    }
    if (paused())
        session_.resume(now);
    else {
        if (!session_.start(setup_, now))
            return;
        ++sessionId_;
    }
    refresh(session_.update(now));
}

void Timer::endSession(int expectedSession)
{
    if (!active() || expectedSession != sessionId_)
        return;
    session_.reset();
    refresh(Sound::Silent);
}

void Timer::refresh(Sound sound)
{
    if (running())
        ticker_.start(int(session_.nextUpdate(clock_.elapsed())));
    else
        ticker_.stop();
    if (sound != Sound::Silent)
        emit cue(int(sound));
    emit stateChanged();
}
