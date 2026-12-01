"""Download the packages currently published on the site.

Usage: fetch-published.py <base-url> <output-directory>
       fetch-published.py --list <base-url>

The output directory mirrors the site layout, so it can be passed to
scripts/build-repo.sh as the existing site. A site that does not exist yet
(first publication) results in an empty directory.
"""
import gzip
import os
import sys
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET

RPM_DIRS = ["almalinux/9/x86_64", "amazonlinux/2023/x86_64"]


def get(url):
    try:
        with urllib.request.urlopen(url, timeout=60) as resp:
            return resp.read()
    except urllib.error.HTTPError as err:
        if err.code == 404:
            return None
        raise


def save(base, out, rel):
    if out is None:
        print(rel)
        return
    data = get(f"{base}/{rel}")
    if data is None:
        raise SystemExit(f"missing published file: {rel}")
    path = os.path.join(out, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    print(f"fetched {rel}")


def main():
    if sys.argv[1] == "--list":
        base, out = sys.argv[2].rstrip("/"), None
    else:
        base, out = sys.argv[1].rstrip("/"), sys.argv[2]
        os.makedirs(out, exist_ok=True)

    packages = get(f"{base}/ubuntu/dists/noble/main/binary-amd64/Packages")
    if packages:
        for line in packages.decode().splitlines():
            if line.startswith("Filename: "):
                save(base, out, "ubuntu/" + line.split(": ", 1)[1])

    ns = {"repo": "http://linux.duke.edu/metadata/repo",
          "common": "http://linux.duke.edu/metadata/common"}
    for d in RPM_DIRS:
        repomd = get(f"{base}/{d}/repodata/repomd.xml")
        if not repomd:
            continue
        root = ET.fromstring(repomd)
        href = None
        for data in root.findall("repo:data", ns):
            if data.get("type") == "primary":
                href = data.find("repo:location", ns).get("href")
        primary = ET.fromstring(gzip.decompress(get(f"{base}/{d}/{href}")))
        for pkg in primary.findall("common:package", ns):
            save(base, out, f"{d}/" + pkg.find("common:location", ns).get("href"))


if __name__ == "__main__":
    main()
