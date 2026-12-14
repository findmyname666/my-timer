#include "../src/session.h"

#ifdef NDEBUG
#error "Session tests require assertions to be enabled"
#endif

#include <cassert>

int main()
{
    Session timer;
    Setup setup;
    assert(timer.start(setup, 1000));
    assert(timer.phase() == Session::Prep);
    assert(timer.update(15999) == Sound::Silent);
    for (int round = 1; round <= 30; ++round) {
        const auto start = 16000 + (round - 1) * 330000;
        assert(timer.update(start) == Sound::SingleGong);
        assert(timer.round() == round && timer.phase() == Session::Work);
        assert(timer.update(start + 150000) == Sound::DeskBell);
        assert(timer.update(start + 240000) == Sound::DoubleBell);
        assert(timer.update(start + 300000) == Sound::TripleGong);
        assert(timer.phase() == (round == 30 ? Session::Finished : Session::Rest));
    }
    assert(timer.update(9886000) == Sound::Silent);

    setup.prep = 0;
    setup.work = 1;
    setup.rest = 0;
    setup.rounds = 2;
    setup.cues = {{2, Sound::DoubleBell}, {1, Sound::DeskBell}};
    assert(timer.start(setup, 0));
    assert(timer.update(0) == Sound::SingleGong);
    assert(timer.nextUpdate(0) == 10);
    assert(timer.pause(9) == Sound::Silent);
    assert(timer.remaining(1000) == 991);
    assert(timer.update(1000) == Sound::Silent);
    timer.resume(1000);
    assert(timer.update(1001) == Sound::DeskBell);
    assert(timer.update(1011) == Sound::DoubleBell);
    assert(timer.update(1991) == Sound::TripleGong);
    assert(timer.update(1991) == Sound::Silent);
    assert(timer.round() == 2 && timer.phase() == Session::Work);
    assert(timer.update(2991) == Sound::TripleGong);
    assert(timer.phase() == Session::Finished);

    setup.cues.clear();
    setup.startSound = Sound::DeskBell;
    setup.endSound = Sound::DoubleBell;
    assert(timer.start(setup, 0));
    assert(timer.update(0) == Sound::DeskBell);
    assert(timer.update(999) == Sound::Silent);
    assert(timer.update(1000) == Sound::DoubleBell);
    assert(timer.update(2000) == Sound::DoubleBell);

    setup.cues = {{75, Sound::Whistle}, {50, Sound::Snare}, {25, Sound::Chime}};
    assert(timer.start(setup, 0));
    assert(timer.update(0) == Sound::DeskBell);
    assert(timer.update(249) == Sound::Silent);
    assert(timer.update(250) == Sound::Chime);
    assert(timer.update(500) == Sound::Snare);
    assert(timer.update(750) == Sound::Whistle);
    assert(timer.update(751) == Sound::Silent);
    // A delayed update skips the previous round end and earlier cues.
    assert(timer.update(1750) == Sound::Whistle);
    assert(timer.update(1751) == Sound::Silent);

    setup.cues.push_back({50, Sound::DeskBell});
    assert(!timer.start(setup, 0));
    timer.reset();
    assert(timer.phase() == Session::Idle);
}
