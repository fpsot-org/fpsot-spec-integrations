# SPDX-License-Identifier: Apache-2.0
"""Checks the pin files of the FPSOT integrations specification (INT-011).

Usage: python3 -I adapters/check-pins.py [ROOT]

Each adapters/<target>.yaml holds the pins of one target page. The check reads them with the
Python standard library and PyYAML, and reports every failure with the rule it breaks.

- Each pin has a product, a repository, a tag, a full forty-character commit, a date read in ISO
  8601 form, a license from the fixed list of the model, and the three marks licenseVerified,
  networkCopyleft and apiVersion.
- No pin says latest, main, master or HEAD in its tag or its API version.
- A pin whose tag is none says so in its note.
- The English and the French page of the target quote the tag, the commit and the date read of each
  pin, so the page text and the pin file agree.
- Every pin of a target names that target, and every target page has a pin file.
"""
import glob
import os
import re
import sys

import yaml

COMMIT = re.compile(r"^[0-9a-f]{40}$")
DATE = re.compile(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}$")
FLOATING = re.compile(r"(?i)\b(latest|main|master|HEAD)\b")
TARGETS = ("notify", "json-forms", "gc-forms", "demarche-numerique", "odk", "civil-registration", "benefits",
           "open-data", "consultations")
LICENSES = {"MIT", "MPL-2.0", "LGPL-3.0-only", "AGPL-3.0-only", "Apache-2.0", "BSD-2-Clause", "CC0-1.0", "CC-BY-4.0",
            "CC-BY-SA-4.0", "not-asserted"}
REQUIRED = ("code", "target", "product", "repository", "tag", "commit", "dateRead", "license", "licenseVerified",
            "networkCopyleft", "apiVersion")

failures = []


def fail(where, message, rule="INT-011"):
    failures.append(f"FAIL: {where}: {message} ({rule})")


def page_text(root, lang, target):
    path = os.path.join(root, "spec", lang, f"{target}.adoc")
    if not os.path.exists(path):
        fail(os.path.relpath(path, root), "the page of the target is missing", "INT-004")
        return ""
    with open(path, encoding="utf-8") as f:
        return f.read()


def main(root):
    for target in TARGETS:
        path = os.path.join(root, "adapters", f"{target}.yaml")
        where = os.path.relpath(path, root)
        if not os.path.exists(path):
            fail(where, "the pin file of the target is missing")
            continue
        with open(path, encoding="utf-8") as f:
            doc = yaml.safe_load(f)
        pins = (doc or {}).get("pins") or []
        if not pins:
            fail(where, "holds no pin")
        pages = {lang: page_text(root, lang, target) for lang in ("en", "fr")}
        codes = set()
        for pin in pins:
            code = pin.get("code", "?")
            w = f"{where} pin {code}"
            if code in codes:
                fail(w, "the pin code is used twice")
            codes.add(code)
            for key in REQUIRED:
                if key not in pin or pin[key] in (None, ""):
                    fail(w, f"{key} is missing")
            if pin.get("target") != target:
                fail(w, f"names the target {pin.get('target')} in the file of {target}")
            if not COMMIT.match(str(pin.get("commit", ""))):
                fail(w, "the commit is not a full forty-character lower-case hash")
            for key in ("dateRead", "releaseDate"):
                if key in pin and not DATE.match(str(pin[key])):
                    fail(w, f"{key} is not an ISO 8601 date")
            if pin.get("license") not in LICENSES:
                fail(w, f"the license {pin.get('license')} is not in the fixed list")
            if FLOATING.search(str(pin.get("tag", ""))) or FLOATING.search(str(pin.get("apiVersion", ""))):
                fail(w, "names a floating reference instead of a tag or a commit")
            if pin.get("tag") == "none" and "commit" not in str(pin.get("note", "")).lower():
                fail(w, "has no tag and its note does not say that the pin is a commit")
            if pin.get("license") == "not-asserted" and pin.get("licenseVerified") is True:
                fail(w, "says that an unasserted license was verified")
            for lang, text in pages.items():
                if not text:
                    continue
                if str(pin["commit"]) not in text:
                    fail(w, f"the {lang} page does not quote the commit {pin['commit']}", "INT-011")
                if pin.get("tag") != "none" and str(pin["tag"]) not in text:
                    fail(w, f"the {lang} page does not quote the tag {pin['tag']}", "INT-011")
                if str(pin.get("dateRead", "")) not in text:
                    fail(w, f"the {lang} page does not quote the date read {pin.get('dateRead')}", "INT-011")
    for path in sorted(glob.glob(os.path.join(root, "adapters", "*.yaml"))):
        name = os.path.basename(path)[:-5]
        if name not in TARGETS and not name.endswith("-status-mapping"):
            fail(os.path.relpath(path, root), "is neither a pin file of a target nor a status mapping", "INT-004")
    for f in failures:
        print(f)
    if failures:
        return 1
    print("ok: the pin files are complete and the pages quote them")
    return 0


if __name__ == "__main__":
    sys.exit(main(os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))))
