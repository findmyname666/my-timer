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
    assert(timer.update(15999) == Session::Silent);
    for (int round = 1; round <= 30; ++round) {
        const auto start = 16000 + (round - 1) * 330000;
        assert(timer.update(start) == Session::Start);
        assert(timer.round() == round && timer.phase() == Session::Work);
        assert(timer.update(start + 150000) == Session::First);
        assert(timer.update(start + 240000) == Session::Second);
        assert(timer.update(start + 300000) == Session::End);
        assert(timer.phase() == (round == 30 ? Session::Finished : Session::Rest));
    }
    assert(timer.update(9886000) == Session::Silent);

    setup.prep = 0;
    setup.work = 1;
    setup.rest = 0;
    setup.rounds = 2;
    setup.firstCue = 1;
    setup.secondCue = 2;
    assert(timer.start(setup, 0));
    assert(timer.update(0) == Session::Start);
    assert(timer.nextUpdate(0) == 10);
    assert(timer.pause(9) == Session::Silent);
    assert(timer.remaining(1000) == 991);
    assert(timer.update(1000) == Session::Silent);
    timer.resume(1000);
    assert(timer.update(1001) == Session::First);
    assert(timer.update(1011) == Session::Second);
    assert(timer.update(1991) == Session::End);
    assert(timer.update(1991) == Session::Silent);
    assert(timer.round() == 2 && timer.phase() == Session::Work);
    assert(timer.update(2991) == Session::End);
    assert(timer.phase() == Session::Finished);

    setup.firstCue = setup.secondCue;
    assert(!timer.start(setup, 0));
    timer.reset();
    assert(timer.phase() == Session::Idle);
}
