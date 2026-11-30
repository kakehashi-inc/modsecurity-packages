# Based on the Fedora-derived mod_security_crs spec file shipped by
# Amazon Linux 2023. Version and release are passed in by the build script
# from versions.env. The rules are installed unmodified (no patches).
%{!?crs_version: %global crs_version 0}
%{!?crs_release: %global crs_release 0}

Summary: ModSecurity Rules
Name: mod_security_crs
Version: %{crs_version}
Release: %{crs_release}
License: Apache-2.0
URL: https://coreruleset.org/
Source0: coreruleset-%{version}-minimal.tar.gz
Source1: 000-crs-plugins-before.conf
Source2: zzz-crs-plugins-after.conf
Source3: owasp-crs-nginx.load
Source4: modsecurity_includes.conf
BuildArch: noarch
Requires: mod_security >= 2.9.6
Obsoletes: mod_security_crs-extras < 3.0.0

%description
This package provides the OWASP CRS base rules for mod_security.

%package nginx
Summary: ModSecurity Rules for nginx
Requires: nginx-mod-modsecurity

%description nginx
This package provides the OWASP CRS base rules for the ModSecurity v3 nginx
connector (nginx-mod-modsecurity). The rules are installed in
/usr/share/mod_security_crs-nginx and the settings in /etc/nginx/modsecurity_crs.

%prep
%setup -q -n coreruleset-%{version}

%build

%install
install -d %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/activated_rules
install -d %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/plugins
install -d %{buildroot}%{_datarootdir}/mod_modsecurity_crs/rules

# Exclusion rules (before and after CRS)
install -m0644 rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf.example %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/activated_rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf
install -m0644 rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf.example %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/activated_rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf

install -m0644 rules/*.conf %{buildroot}%{_datarootdir}/mod_modsecurity_crs/rules/
install -m0644 rules/*.data %{buildroot}%{_datarootdir}/mod_modsecurity_crs/rules/
install -m0644 crs-setup.conf.example %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/crs-setup.conf

# Plugins. Files in activated_rules are loaded in name order, so the
# "000-" file is read after crs-setup.conf and before the rules, and the
# "zzz-" file after the rules.
install -m0644 plugins/*.conf %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/plugins/
install -m0644 %{SOURCE1} %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/activated_rules/
install -m0644 %{SOURCE2} %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/activated_rules/

# Activate base rules
for f in $(ls %{buildroot}%{_datarootdir}/mod_modsecurity_crs/rules/); do
    ln -s %{_datarootdir}/mod_modsecurity_crs/rules/$f %{buildroot}%{_sysconfdir}/httpd/modsecurity.d/activated_rules/$f
done

# nginx: an independent copy of the rules and settings under /etc/nginx
install -d %{buildroot}%{_datarootdir}/mod_security_crs-nginx/rules
install -d %{buildroot}%{_sysconfdir}/nginx/modsecurity_crs/plugins
install -m0644 rules/*.conf rules/*.data %{buildroot}%{_datarootdir}/mod_security_crs-nginx/rules/
install -m0644 rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf.example %{buildroot}%{_sysconfdir}/nginx/modsecurity_crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf
install -m0644 rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf.example %{buildroot}%{_sysconfdir}/nginx/modsecurity_crs/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf
install -m0644 crs-setup.conf.example %{buildroot}%{_sysconfdir}/nginx/modsecurity_crs/crs-setup.conf
install -m0644 plugins/*.conf %{buildroot}%{_sysconfdir}/nginx/modsecurity_crs/plugins/
install -m0644 %{SOURCE3} %{buildroot}%{_datarootdir}/mod_security_crs-nginx/owasp-crs.load
install -m0644 %{SOURCE4} %{buildroot}%{_sysconfdir}/nginx/modsecurity_includes.conf

%files
%license LICENSE
%doc docs/README.md docs/INSTALL.md docs/KNOWN_BUGS.md docs/CHANGES.md
%config(noreplace) %{_sysconfdir}/httpd/modsecurity.d/activated_rules/*
%config(noreplace) %{_sysconfdir}/httpd/modsecurity.d/crs-setup.conf
%dir %{_sysconfdir}/httpd/modsecurity.d/plugins
%config(noreplace) %{_sysconfdir}/httpd/modsecurity.d/plugins/*
%{_datarootdir}/mod_modsecurity_crs

%files nginx
%license LICENSE
%doc docs/README.md docs/INSTALL.md docs/KNOWN_BUGS.md docs/CHANGES.md
%dir %{_sysconfdir}/nginx/modsecurity_crs
%config(noreplace) %{_sysconfdir}/nginx/modsecurity_crs/crs-setup.conf
%config(noreplace) %{_sysconfdir}/nginx/modsecurity_crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf
%config(noreplace) %{_sysconfdir}/nginx/modsecurity_crs/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf
%dir %{_sysconfdir}/nginx/modsecurity_crs/plugins
%config(noreplace) %{_sysconfdir}/nginx/modsecurity_crs/plugins/*
%config(noreplace) %{_sysconfdir}/nginx/modsecurity_includes.conf
%{_datarootdir}/mod_security_crs-nginx
