#pragma once

#include <cstddef>
#include <cstdint>
#include <vector>

// These values are stored in timer settings and profiles.
enum class Sound { Silent, SingleGong, DeskBell, DoubleBell, TripleGong, Chime, Snare, Whistle };

struct RoundCue {
    int percent;
    Sound sound;
};

struct Setup {
    int prep = 15;
    int work = 300;
    int rounds = 30;
    int rest = 30;
    Sound startSound = Sound::SingleGong;
    Sound endSound = Sound::TripleGong;
    std::vector<RoundCue> cues {{50, Sound::DeskBell}, {80, Sound::DoubleBell}};

    bool valid() const;
};

class Session {
public:
    using Millis = std::int64_t;
    enum Phase { Idle, Prep, Work, Rest, Finished };

    static Millis cueOffset(int workSeconds, int percent);

    bool start(const Setup &setup, Millis now);
    void reset();
    Sound update(Millis now);
    Sound pause(Millis now);
    void resume(Millis now);

    Phase phase() const;
    int round() const;
    Millis remaining(Millis now) const;
    bool paused() const { return paused_; }
    bool running() const;
    Millis nextUpdate(Millis now) const;

private:
    struct Step { Phase phase; int round; Millis end; };
    struct Event { Millis time; Sound sound; };

    Millis elapsed(Millis now) const;

    std::vector<Step> steps_;
    std::vector<Event> events_;
    std::size_t step_ = 0;
    std::size_t event_ = 0;
    Millis started_ = 0;
    Millis pausedAt_ = 0;
    bool paused_ = false;
};
