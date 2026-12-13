#include "timer.h"

namespace {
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
    const auto read = [this](const char *key, int fallback) {
        bool ok = false;
        const int value = settings_.value(QString::fromLatin1(key), fallback).toInt(&ok);
        return ok ? value : fallback;
    };
    if (settings_.contains(QStringLiteral("timerState"))) {
        const auto state = settings_.value(QStringLiteral("timerState")).toMap();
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
    } else {
        const Setup saved {read("prep", 15), read("work", 300), read("rounds", 30),
                           read("rest", 30), Sound::SingleGong, Sound::TripleGong,
                           {{read("firstCue", 50), Sound::DeskBell},
                            {read("secondCue", 80), Sound::DoubleBell}}};
        if (saved.valid())
            setup_ = saved;
    }
    clock_.start();
    ticker_.setSingleShot(true);
    ticker_.setTimerType(Qt::PreciseTimer);
    connect(&ticker_, &QTimer::timeout, this, [this] {
        refresh(session_.update(clock_.elapsed()));
    });
}

QVariantMap Timer::setup() const
{
    return encodeSetup(setup_);
}

int Timer::remaining() const
{
    return int((session_.remaining(clock_.elapsed()) + 999) / 1000);
}

void Timer::persist()
{
    const QVariantMap state {{QStringLiteral("setup"), setup()},
                             {QStringLiteral("profiles"), profiles_},
                             {QStringLiteral("selectedProfile"), selectedProfile_}};
    settings_.setValue(QStringLiteral("timerState"), state);
    settings_.sync();
}

bool Timer::saveSetup(const QVariantMap &values)
{
    Setup draft;
    if (active() || !decodeSetup(values, draft))
        return false;
    if (setup() != encodeSetup(draft)) {
        setup_ = draft;
        persist();
        emit setupChanged();
    }
    return true;
}

bool Timer::saveProfile(const QString &name, const QVariantMap &values, bool update)
{
    const auto title = name.trimmed();
    Setup draft;
    if (active() || title.isEmpty() || title.size() > 60 || profiles_.contains(title) != update
            || (update && title != selectedProfile_) || !decodeSetup(values, draft))
        return false;
    setup_ = draft;
    profiles_.insert(title, encodeSetup(draft));
    selectedProfile_ = title;
    persist();
    emit setupChanged();
    emit profilesChanged();
    return true;
}

bool Timer::loadProfile(const QString &name)
{
    if (active() || !decodeSetup(profiles_.value(name).toMap(), setup_))
        return false;
    selectedProfile_ = name;
    persist();
    emit setupChanged();
    emit profilesChanged();
    return true;
}

bool Timer::removeProfile(const QString &name)
{
    if (active() || !profiles_.remove(name))
        return false;
    if (selectedProfile_ == name)
        selectedProfile_.clear();
    persist();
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
