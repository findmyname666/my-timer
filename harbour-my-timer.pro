TARGET = harbour-my-timer
CONFIG += sailfishapp c++14
QT += quick
SOURCES += src/main.cpp src/session.cpp src/timer.cpp
HEADERS += src/session.h src/timer.h

qml.files = qml/*.qml
qml.path = /usr/share/harbour-my-timer/qml
sounds.files = sounds/*.wav
sounds.path = /usr/share/harbour-my-timer/sounds
INSTALLS += qml sounds
SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172
