Name: harbour-my-timer
Version: 0.1.0
Release: 0.rc.12
Summary: Offline interval timer for Sailfish OS
License: MIT AND CC0-1.0
Source0: %{name}-%{version}.tar.bz2
BuildRequires: pkgconfig(sailfishapp)
BuildRequires: pkgconfig(Qt5Quick)
Requires: sailfishsilica-qt5
Requires: libkeepalive
Requires: nemo-qml-plugin-notifications-qt5
Requires: qt5-qtdeclarative-import-multimedia

%description
An offline interval timer with preparation, work and rest phases and audible cues.

%prep
%setup -q

%build
%qmake5
make %{?_smp_mflags}

%install
%qmake5_install
install -Dm644 LICENSE %{buildroot}%{_datadir}/%{name}/LICENSE

%files
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
