"""Print the failed test identifiers from a go-ftw JSON report, one per line, sorted."""
import json
import sys


def main():
    with open(sys.argv[1], encoding="utf-8") as f:
        text = f.read().strip()
    if not text:
        sys.exit("go-ftw produced no report; the run did not complete")
    data = json.loads(text)
    failed = data.get("failed") or []
    for item in sorted(set(failed)):
        print(item)


if __name__ == "__main__":
    main()
