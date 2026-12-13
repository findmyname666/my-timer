#include "timer.h"

Timer::Timer(QObject *parent) : QObject(parent)
{
    const auto read = [this](const char *key, int fallback) {
        bool ok = false;
        const int value = settings_.value(QString::fromLatin1(key), fallback).toInt(&ok);
        return ok ? value : fallback;
    };
    const Setup saved {read("prep", 15), read("work", 300), read("rounds", 30),
                       read("rest", 30), read("firstCue", 50), read("secondCue", 80)};
    if (saved.valid())
        setup_ = saved;
    clock_.start();
    ticker_.setSingleShot(true);
    ticker_.setTimerType(Qt::PreciseTimer);
    connect(&ticker_, &QTimer::timeout, this, [this] {
        refresh(session_.update(clock_.elapsed()));
    });
}

QVariantMap Timer::setup() const
{
    return {{QStringLiteral("prep"), setup_.prep}, {QStringLiteral("work"), setup_.work},
            {QStringLiteral("rounds"), setup_.rounds}, {QStringLiteral("rest"), setup_.rest},
            {QStringLiteral("firstCue"), setup_.firstCue}, {QStringLiteral("secondCue"), setup_.secondCue}};
}

int Timer::remaining() const
{
    return int((session_.remaining(clock_.elapsed()) + 999) / 1000);
}

bool Timer::saveSetup(int prep, int work, int rounds, int rest, int firstCue, int secondCue)
{
    const Setup draft {prep, work, rounds, rest, firstCue, secondCue};
    if (active() || !draft.valid())
        return false;
    setup_ = draft;
    const auto values = setup();
    for (auto it = values.cbegin(); it != values.cend(); ++it)
        settings_.setValue(it.key(), it.value());
    settings_.sync();
    emit setupChanged();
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
    refresh(Session::Silent);
}

void Timer::refresh(Session::Cue sound)
{
    if (running())
        ticker_.start(int(session_.nextUpdate(clock_.elapsed())));
    else
        ticker_.stop();
    emit stateChanged();
    if (sound != Session::Silent)
        emit cue(sound);
}
