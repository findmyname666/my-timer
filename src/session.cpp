#include "session.h"

#include <algorithm>

bool Setup::valid() const
{
    return prep >= 0 && prep <= 600 && work >= 1 && work <= 3600
        && rounds >= 1 && rounds <= 99 && rest >= 0 && rest <= 3600
        && firstCue >= 1 && firstCue < secondCue && secondCue <= 99;
}

Session::Millis Session::cueOffset(int workSeconds, int percent)
{
    return Millis(workSeconds) * percent * 10;
}

bool Session::start(const Setup &setup, Millis now)
{
    if (!setup.valid())
        return false;

    reset();
    started_ = now;
    Millis time = Millis(setup.prep) * 1000;
    if (time > 0)
        steps_.push_back({Prep, 0, time});

    for (int round = 1; round <= setup.rounds; ++round) {
        if (round == 1 || setup.rest > 0)
            events_.push_back({time, Start});
        events_.push_back({time + cueOffset(setup.work, setup.firstCue), First});
        events_.push_back({time + cueOffset(setup.work, setup.secondCue), Second});
        time += Millis(setup.work) * 1000;
        events_.push_back({time, End});
        steps_.push_back({Work, round, time});
        if (round < setup.rounds && setup.rest > 0) {
            time += Millis(setup.rest) * 1000;
            steps_.push_back({Rest, round, time});
        }
    }
    return true;
}

void Session::reset()
{
    steps_.clear();
    events_.clear();
    step_ = 0;
    event_ = 0;
    paused_ = false;
}

Session::Millis Session::elapsed(Millis now) const
{
    return std::max<Millis>(0, (paused_ ? pausedAt_ : now) - started_);
}

Session::Cue Session::update(Millis now)
{
    if (!running())
        return Silent;

    const auto age = elapsed(now);
    while (step_ < steps_.size() && age >= steps_[step_].end)
        ++step_;

    // After a stall, play the most recent cue once instead of replaying a backlog.
    Cue cue = Silent;
    while (event_ < events_.size() && age >= events_[event_].time)
        cue = events_[event_++].cue;
    return cue;
}

Session::Cue Session::pause(Millis now)
{
    const auto cue = update(now);
    if (running()) {
        pausedAt_ = now;
        paused_ = true;
    }
    return cue;
}

void Session::resume(Millis now)
{
    if (paused_) {
        started_ += now - pausedAt_;
        paused_ = false;
    }
}

Session::Phase Session::phase() const
{
    if (steps_.empty())
        return Idle;
    return step_ < steps_.size() ? steps_[step_].phase : Finished;
}

int Session::round() const
{
    return step_ < steps_.size() ? steps_[step_].round
                                 : (steps_.empty() ? 0 : steps_.back().round);
}

Session::Millis Session::remaining(Millis now) const
{
    return step_ < steps_.size() ? std::max<Millis>(0, steps_[step_].end - elapsed(now)) : 0;
}

bool Session::running() const
{
    return step_ < steps_.size() && !paused_;
}

Session::Millis Session::nextUpdate(Millis now) const
{
    const auto left = remaining(now);
    const auto untilDisplayChange = left > 0 ? (left - 1) % 1000 + 1 : 0;
    const auto untilCue = event_ < events_.size() ? events_[event_].time - elapsed(now)
                                                  : untilDisplayChange;
    return std::max<Millis>(1, std::min(untilDisplayChange, untilCue));
}
