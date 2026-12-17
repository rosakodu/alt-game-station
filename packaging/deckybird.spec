Name: deckybird
Version: %{!?pkg_version:2026.51.0.2}%{?pkg_version}
Release: %{!?pkg_release:alt1}%{?pkg_release}
Summary: DeckyBird browser AppImage for ALT Game Station
License: BSD-2-Clause
Group: Networking/WWW
Url: https://github.com/Kowalski-coder/DeckyBird
ExclusiveArch: x86_64
AutoReqProv: no

%global _enable_debug_packages 0
%global debug_package %{nil}
%define __spec_install_post %{nil}

%description
DeckyBird web browser AppImage packaged for ALT Game Station APT repository updates.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt/deckybird
install -m 0755 %{_sourcedir}/DeckyBird.AppImage %{buildroot}/opt/deckybird/DeckyBird.AppImage

%files
%defattr(-,root,root,-)
%dir /opt/deckybird
/opt/deckybird/DeckyBird.AppImage
