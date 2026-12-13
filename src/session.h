#pragma once

#include <cstddef>
#include <cstdint>
#include <vector>

struct Setup {
    int prep = 15;
    int work = 300;
    int rounds = 30;
    int rest = 30;
    int firstCue = 50;
    int secondCue = 80;

    bool valid() const;
};

class Session {
public:
    using Millis = std::int64_t;
    enum Phase { Idle, Prep, Work, Rest, Finished };
    enum Cue { Silent, Start, First, Second, End };

    static Millis cueOffset(int workSeconds, int percent);

    bool start(const Setup &setup, Millis now);
    void reset();
    Cue update(Millis now);
    Cue pause(Millis now);
    void resume(Millis now);

    Phase phase() const;
    int round() const;
    Millis remaining(Millis now) const;
    bool paused() const { return paused_; }
    bool running() const;
    Millis nextUpdate(Millis now) const;

private:
    struct Step { Phase phase; int round; Millis end; };
    struct Event { Millis time; Cue cue; };

    Millis elapsed(Millis now) const;

    std::vector<Step> steps_;
    std::vector<Event> events_;
    std::size_t step_ = 0;
    std::size_t event_ = 0;
    Millis started_ = 0;
    Millis pausedAt_ = 0;
    bool paused_ = false;
};
