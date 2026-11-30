# Based on the Fedora EPEL 9 nginx-mod-modsecurity spec file. The same file
# builds for AlmaLinux 9 and Amazon Linux 2023 against the nginx-mod-devel
# package of each OS; the module requires the nginx(abi) of that nginx.
# Version and release are passed in by the build script from versions.env.
# The sources are the verified upstream release archives: the connector, and
# modsecurity.conf-recommended and unicode.mapping from the ModSecurity v3
# release.
%{!?connector_version: %global connector_version 0}
%{!?connector_release: %global connector_release 0}

Name:           nginx-mod-modsecurity
Version:        %{connector_version}
Release:        %{connector_release}%{?dist}
Summary:        ModSecurity v3 nginx connector

License:        Apache-2.0
URL:            https://github.com/owasp-modsecurity/ModSecurity-nginx
Source0:        %{url}/releases/download/v%{version}/ModSecurity-nginx-v%{version}.tar.gz
Source1:        modsecurity.conf-recommended
Source2:        unicode.mapping
Source3:        nginx.conf.modsecurity

BuildRequires:  gcc
BuildRequires:  libmodsecurity-devel
BuildRequires:  nginx-mod-devel
BuildRequires:  pcre2-devel
Requires:       nginx-filesystem

%description
The ModSecurity-nginx connector is the connection point between nginx and
libmodsecurity (ModSecurity v3). Said another way, this project provides a
communication channel between nginx and libmodsecurity. This connector is
required to use LibModSecurity with nginx.

The ModSecurity-nginx connector takes the form of an nginx module. The module
simply serves as a layer of communication between nginx and ModSecurity

%prep
%autosetup -n ModSecurity-nginx-v%{version}

# Change default path to avoid issues with SELinux
sed -i 's:/var/log/modsec_audit.log:/var/log/nginx/modsec_audit.log:' %{SOURCE1}

%build
%nginx_modconfigure
%nginx_modbuild

%install
pushd %{_vpath_builddir}
install -dm 0755 %{buildroot}%{nginx_moddir}
install -pm 0755 ngx_http_modsecurity_module.so %{buildroot}%{nginx_moddir}
install -dm 0755 %{buildroot}%{nginx_modconfdir}
echo 'load_module "%{nginx_moddir}/ngx_http_modsecurity_module.so";' \
    > %{buildroot}%{nginx_modconfdir}/mod-modsecurity.conf
popd
install -dm 0755 %{buildroot}%{_sysconfdir}/nginx/conf.d/
install -pm 0644 %{SOURCE1} %{buildroot}%{_sysconfdir}/nginx/modsecurity.conf
install -pm 0644 %{SOURCE2} %{buildroot}%{_sysconfdir}/nginx/unicode.mapping
install -pm 0644 %{SOURCE3} %{buildroot}%{_sysconfdir}/nginx/nginx.conf.modsecurity

%files
%license LICENSE
%doc README.md
%{nginx_moddir}/ngx_http_modsecurity_module.so
%{nginx_modconfdir}/mod-modsecurity.conf
%config(noreplace) %{_sysconfdir}/nginx/modsecurity.conf
%{_sysconfdir}/nginx/nginx.conf.modsecurity
%{_sysconfdir}/nginx/unicode.mapping

%changelog
