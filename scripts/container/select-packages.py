"""Select the packages to publish.

Reads /work/pool/<os>/ and writes the selection to <output>/<os>/.
Debug symbol packages are dropped. For each package name only the newest
<keep> versions are kept. Versions are compared with the native dpkg and rpm
algorithms.
"""
import functools
import os
import shutil
import subprocess
import sys

import apt_pkg
import rpm

apt_pkg.init_system()


def deb_info(path):
    out = subprocess.run(["dpkg-deb", "-f", path, "Package", "Version"],
                         check=True, capture_output=True, text=True).stdout
    fields = dict(line.split(": ", 1) for line in out.strip().splitlines())
    return fields["Package"], fields["Version"]


def rpm_info(path):
    out = subprocess.run(["rpm", "-qp", "--nosignature", "--qf",
                          "%{NAME}|%{EPOCHNUM}|%{VERSION}|%{RELEASE}", path],
                         check=True, capture_output=True, text=True).stdout
    name, epoch, version, release = out.split("|")
    return name, (epoch, version, release)


def is_debug(name, path):
    return (path.endswith(".ddeb") or name.endswith("-dbgsym")
            or name.endswith("-debuginfo") or name.endswith("-debugsource"))


def main():
    pool, keep, output = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    for os_name in sorted(os.listdir(pool)):
        src = os.path.join(pool, os_name)
        dst = os.path.join(output, os_name)
        os.makedirs(dst, exist_ok=True)
        groups = {}
        for fname in sorted(os.listdir(src)):
            path = os.path.join(src, fname)
            if fname.endswith(".deb"):
                name, ver = deb_info(path)
                cmp = apt_pkg.version_compare
            elif fname.endswith(".rpm"):
                name, ver = rpm_info(path)
                cmp = rpm.labelCompare
            else:
                continue
            if is_debug(name, path):
                continue
            groups.setdefault(name, {})[ver] = (path, cmp)
        for name, versions in groups.items():
            cmp = next(iter(versions.values()))[1]
            ordered = sorted(versions, key=functools.cmp_to_key(cmp), reverse=True)
            for ver in ordered[:keep]:
                shutil.copy2(versions[ver][0], dst)


if __name__ == "__main__":
    main()
