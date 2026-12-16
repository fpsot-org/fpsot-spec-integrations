#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Tests examples/check-examples.py and adapters/check-pins.py: the repository passes, and each
# broken copy fails for the reason that its case names. Each case copies the files that the check
# reads, breaks one rule, and expects the check to report that rule. When linkml-validate is on
# the PATH, the examples and the adapters data are also validated against the LinkML model. When
# pyshacl is importable, the DCAT example is validated against the DCAT-AP 3.0.1 shapes, which the
# test downloads from the pinned commit; otherwise it says so and skips that step.
#
# FPSOT_EXAMPLE_TOOLS=required, which the action setup-example-tools of fpsot-org/GitHub-Actions
# sets in CI, makes a missing LinkML, rdflib or pyshacl fail the run. Without it, as on a
# workstation, the steps that need a missing tool are skipped with a note.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
check="$here/examples/check-examples.py"
pins="$here/adapters/check-pins.py"
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

missing=""
command -v linkml-validate >/dev/null 2>&1 || missing="$missing linkml-validate"
python3 -c 'import rdflib' >/dev/null 2>&1 || missing="$missing rdflib"
python3 -c 'import pyshacl' >/dev/null 2>&1 || missing="$missing pyshacl"
if [ -n "$missing" ] && [ "${FPSOT_EXAMPLE_TOOLS:-}" = required ]; then
  echo "FAIL: FPSOT_EXAMPLE_TOOLS=required, but these tools are missing:$missing"
  echo "Install them with the action setup-example-tools of fpsot-org/GitHub-Actions, or unset the variable."
  exit 1
fi

if ! python3 -I "$check" "$here"; then
  echo "FAIL: the repository itself does not pass check-examples.py"; fail=1
fi
if ! python3 -I "$pins" "$here"; then
  echo "FAIL: the repository itself does not pass check-pins.py"; fail=1
fi

# LinkML validation against the model.
if command -v linkml-validate >/dev/null 2>&1; then
  lfail=0
  lv() {
    local out
    if ! out=$(linkml-validate -s "$here/model/integrations.yaml" -C "$1" "$2" 2>&1); then
      echo "FAIL: linkml-validate $1 ${2#"$here"/}:"; echo "$out" | head -5; lfail=1
    fi
  }
  for f in "$here"/examples/*/integrations.json; do lv IntegrationsContainer "$f"; done
  for f in "$here"/adapters/*.yaml "$here"/adapters/open-data/*.yaml; do lv IntegrationsContainer "$f"; done
  if [ $lfail -eq 0 ]; then echo "ok: linkml-validate accepts the examples and the adapters data"; else fail=1; fi
else
  echo "note: linkml-validate is not installed, so only the structural check runs"
fi

# The concept schemes: each Turtle source passes the checks of the vocabularies specification
# (VOC-054), matches its enumeration of the model (VOC-060 to VOC-063), and its JSON-LD and CSV
# files are generated from it (VOC-050 to VOC-052). vocabularies/check-scheme.py is an unchanged
# copy of model/check-scheme.py of fpsot-spec-vocabularies v0.1.0; it needs rdflib, which comes
# with LinkML.
if python3 -c 'import rdflib' >/dev/null 2>&1; then
  vfail=0
  for ttl in "$here"/vocabularies/*.ttl; do
    n=${ttl%.ttl}
    enum=$(python3 -I -c 'import sys, yaml
m = yaml.safe_load(open(sys.argv[1], encoding="utf-8")); s = "https://fpsot.org/vocabularies/" + sys.argv[2]
print(next(k for k, e in m["enums"].items() if s in (e.get("see_also") or [])))' "$here/model/integrations.yaml" "$(basename "$n")")
    if ! out=$(python3 -I "$here/vocabularies/check-scheme.py" "$ttl" "$here/model/integrations.yaml" "$enum" 2>&1); then
      echo "FAIL: ${ttl#"$here"/}:"; echo "$out" | head -5; vfail=1
    fi
    for ext in jsonld csv; do
      if ! python3 -I "$here/vocabularies/check-scheme.py" "--$ext" "$ttl" | cmp -s - "$n.$ext"; then
        echo "FAIL: ${n#"$here"/}.$ext is not generated from its Turtle source"; vfail=1
      fi
    done
  done
  [ $vfail -eq 0 ] && echo "ok: the concept schemes pass the checks of the vocabularies specification" || fail=1
else
  echo "note: rdflib is not installed, so the concept schemes are checked only against the model"
fi

# The DCAT example against the DCAT-AP 3.0.1 shapes (INT-091). The shapes file is the one of the
# pinned commit of SEMICeu/DCAT-AP (adapters/open-data.yaml, pin dcat-ap).
if python3 -c 'import pyshacl' >/dev/null 2>&1; then
  shapes="$tmp/dcat-ap-SHACL.ttl"
  url="https://raw.githubusercontent.com/SEMICeu/DCAT-AP/4470b8ea907b7eb9ec55ab22befd1ecd2210ff32/releases/3.0.1/shacl/dcat-ap-SHACL.ttl"
  if [ -n "${DCAT_AP_SHAPES:-}" ] && [ -f "$DCAT_AP_SHAPES" ]; then
    cp "$DCAT_AP_SHAPES" "$shapes"
  else
    curl -sSf -m 120 -o "$shapes" "$url" || shapes=""
  fi
  if [ -n "$shapes" ]; then
    if out=$(python3 -I -m pyshacl -s "$shapes" -sf turtle -df turtle "$here/examples/open-data-permits/permits-export.ttl" 2>&1); then
      echo "ok: pyshacl accepts the DCAT example against dcat-ap-SHACL.ttl of DCAT-AP 3.0.1"
    else
      echo "FAIL: pyshacl rejects examples/open-data-permits/permits-export.ttl:"; echo "$out" | head -20; fail=1
    fi
  elif [ "${FPSOT_EXAMPLE_TOOLS:-}" = required ]; then
    echo "FAIL: the DCAT-AP shapes could not be downloaded, and FPSOT_EXAMPLE_TOOLS=required"; fail=1
  else
    echo "note: the DCAT-AP shapes could not be downloaded, so the SHACL step is skipped"
  fi
else
  echo "note: pyshacl is not installed, so the DCAT example is checked structurally only (INT-091)"
fi

# setup_case NAME PYTHON: the script runs in a copy of the repository.
setup_case() {
  local name=$1 script=$2 dir="$tmp/$1"
  mkdir -p "$dir"
  cp -r "$here/model" "$here/adapters" "$here/registry" "$here/examples" "$here/vocabularies" "$here/spec" "$dir/"
  (cd "$dir" && python3 -I -c "import json, os, yaml
def rj(p): return json.load(open(p, encoding='utf-8'))
def wj(p, d): json.dump(d, open(p, 'w', encoding='utf-8'), indent=2, ensure_ascii=False)
def ry(p): return yaml.safe_load(open(p, encoding='utf-8'))
def wy(p, d): yaml.safe_dump(d, open(p, 'w', encoding='utf-8'), allow_unicode=True, sort_keys=False)
def rt(p): return open(p, encoding='utf-8').read()
def wt(p, s): open(p, 'w', encoding='utf-8').write(s)
NG, JF, GC, DN, OK = 'examples/notify-gc/', 'examples/json-forms-render/', 'examples/gc-forms-read/', 'examples/demarche-numerique-read/', 'examples/odk-read/'
CR, BF, OD, DC = 'examples/opencrvs-notify-and-trigger/', 'examples/benefits-dci/', 'examples/open-data-permits/', 'examples/decidim-proposals/'
D = 'integrations.json'
def ex(d, i): return d['exchanges'][i]
$script
")
}

# case_fails NAME PATTERN PYTHON: the broken copy fails, and the message matches PATTERN.
case_fails() {
  local name=$1 pattern=$2 script=$3
  setup_case "$name" "$script"
  local out
  out=$(python3 -I "$check" "$tmp/$name" 2>&1; python3 -I "$pins" "$tmp/$name" 2>&1)
  if ! grep -qE -- "$pattern" <<<"$out"; then
    echo "FAIL: case $name did not fail for its rule"; echo "$out" | grep FAIL | head -5; fail=1
  fi
}

# case_passes NAME PYTHON: the changed copy still passes.
case_passes() {
  local name=$1 script=$2
  setup_case "$name" "$script"
  if ! python3 -I "$check" "$tmp/$name" >/dev/null 2>&1; then
    echo "FAIL: case $name should pass"; python3 -I "$check" "$tmp/$name" 2>&1 | grep FAIL | head -5; fail=1
  fi
}

# Review focus 1: a callback that changes state.
case_fails callback-sets-status 'is a callback-received and changed a state: a callback is a hint until the re-read \(INT-012\)' \
  'd = rj(NG + D); ex(d, 1)["stateChanged"] = True; wj(NG + D, d)'
case_fails callback-carries-mapped-value 'is a callback-received and carries a mapped value: the status is set from the re-read only \(INT-012, INT-016\)' \
  'd = rj(NG + D); ex(d, 1)["mappedValue"] = "delivered"; wj(NG + D, d)'
case_fails callback-without-re-read 'callback .* is followed by no re-read of its object \(INT-012\)' \
  'd = rj(NG + D); d["exchanges"] = [e for e in d["exchanges"] if e["kind"] != "re-read"]; d["notificationStatusReads"][0].pop("hintedBy"); wj(NG + D, d)'
case_fails bearer-token-plain-compare 'compared its bearer token without a constant-time compare \(INT-012, INT-025\)' \
  'd = rj(NG + D); ex(d, 1)["verificationDetail"] = {"constantTimeCompare": False}; wj(NG + D, d)'
case_fails callback-unverified 'was accepted with no verification \(INT-012\)' \
  'd = rj(NG + D); ex(d, 1)["verification"] = "none"; wj(NG + D, d)'
case_fails webhook-over-parsed-body 'checked its signature over a parsed body \(INT-053, FEE-070\)' \
  'd = rj(DN + D); ex(d, 0)["verificationDetail"]["signedOverRawBody"] = False; wj(DN + D, d)'
case_fails webhook-outside-window 'was accepted 940 seconds after its timestamp, outside the window \(INT-053\)' \
  'd = rj(DN + D); ex(d, 0)["verificationDetail"]["timestampAgeSeconds"] = 940; wj(DN + D, d)'
case_fails dossier-state-from-webhook 'took its state from a webhook with no re-read of the dossier \(INT-053\)' \
  'd = rj(DN + D); d["exchanges"] = [e for e in d["exchanges"] if e["kind"] != "re-read"]; wj(DN + D, d)'
case_fails trigger-acted-without-re-read 'trigger .* was acted on without a re-read of the event \(INT-074\)' \
  'd = rj(CR + D); d["exchanges"] = [e for e in d["exchanges"] if e["kind"] != "re-read"]; wj(CR + D, d)'
case_fails on-search-sets-state 'is a callback-received and changed a state: a callback is a hint until the re-read \(INT-012\)' \
  'd = rj(BF + D); ex(d, 1)["stateChanged"] = True; wj(BF + D, d)'
case_fails re-read-before-callback 'has a re-read dated before or at the callback: the read follows the hint \(INT-012\)' \
  'd = rj(NG + D); ex(d, 2)["at"] = "2026-12-10T15:02:40Z"; wj(NG + D, d)'
case_fails trigger-receiver-unverified 'receives triggers with no verification of the forward \(INT-072\)' \
  'd = rj(CR + D); d["adapters"][1]["callbackVerification"] = "none"; wj(CR + D, d)'

# Review focus 2: the product as the record.
case_fails adapter-without-system-of-record 'says not which FPSOT record it serves \(INT-010\)' \
  'd = rj(NG + D); del d["adapters"][0]["systemOfRecordNote"]; wj(NG + D, d)'
case_fails notification-record-drifts 'holds pending while its last read mapped delivered \(INT-021, APP-087\)' \
  'd = rj(NG + D); d["notifications"][0]["deliveryStatus"] = "pending"; wj(NG + D, d)'
case_fails submission-not-confirmed 'was never confirmed to the product \(INT-043\)' \
  'd = rj(GC + D); del d["submissionReads"][0]["confirmedAt"]; wj(GC + D, d)'
case_fails submission-confirmed-past-window 'was confirmed after the window of P45D \(INT-043\)' \
  'd = rj(GC + D); d["submissionReads"][0]["confirmedAt"] = "2027-01-20T13:05:30Z"; wj(GC + D, d)'
case_fails contribution-without-platform-ids 'platformIds must be a list with at least one item' \
  'd = rj(DC + D); d["contributionReads"][0]["platformIds"] = []; wj(DC + D, d)'
case_fails results-not-copied 'copies no count or result onto the FPSOT record \(INT-103, INT-010\)' \
  'd = rj(DC + D); c = d["contributionReads"][0]; [c.pop(k) for k in ("proposalCount", "commentCount", "supportCount")]; wj(DC + D, d)'
case_fails confirm-before-read 'was confirmed before it was read and sealed \(INT-043\)' \
  'd = rj(GC + D); d["submissionReads"][0]["confirmedAt"] = "2026-12-09T13:00:00Z"; wj(GC + D, d)'
case_fails first-read-after-30-days 'was first read after the read window of P30D \(INT-043\)' \
  'd = rj(GC + D); s = d["submissionReads"][0]; s["readAt"] = "2027-01-05T13:05:00Z"; s["confirmedAt"] = "2027-01-05T13:06:00Z"; wj(GC + D, d)'
case_fails received-instant-not-the-product 'takes a received instant other than the instant of the product \(INT-042, INT-054, INT-062, APP-041\)' \
  'd = rj(GC + D); d["submissionReads"][0]["receivedAt"] = "2026-12-09T13:05:00Z"; wj(GC + D, d)'

# Review focus 3: personal data leaving or entering.
case_fails personalisation-with-url 'carries a URL to tracking.example.net in personalization link: only a full link on a domain of the body \(INT-023, APP-086\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"][2]["linkDomain"] = "tracking.example.net"; wj(NG + D, d)'
case_fails personalisation-value-stored 'stores the value of personalization reference: an exchange keeps keys, kinds and digests only \(INT-023\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"][0]["value"] = "7K2M-9QPX-4"; wj(NG + D, d)'
case_fails personalisation-with-file 'carries an answer or a file in personalization attachment \(INT-023, APP-085\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"].append({"key": "attachment", "kind": "label"}); wj(NG + D, d)'
case_fails personalisation-with-answer 'carries an answer or a file in personalization answer-income \(INT-023, APP-085\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"].append({"key": "answer-income", "kind": "label"}); wj(NG + D, d)'
case_fails natural-person-in-distribution 'names Prénom Exemple, a natural person, in a distribution \(INT-094, PRM-102\)' \
  'p = OD + "permits-export.ttl"; wt(p, rt(p).replace("Open data desk of the Example City", "Prénom Exemple"))'
case_fails contact-point-is-a-person 'the contact point .Luc Tremblay. is not a declared role name of the body: a contact point is a role or a desk, never a person \(INT-094, PRM-102\)' \
  'p = OD + "permits-export.ttl"; wt(p, rt(p).replace("Open data desk of the Example City", "Luc Tremblay"))'
case_fails notes-hold-a-contact-line 'the field notes holds a contact line: a contact is a role name in its own field, never free text \(INT-094\)' \
  'p = OD + "ckan-donnees-quebec.json"; d = rj(p); d["notes"] = d["notes"] + " Contact: Luc Tremblay."; wj(p, d)'
case_fails author-field-is-a-person 'the field author holds .Luc Tremblay., which is not a declared role name of the body: an author, maintainer or contact is a role, never a person \(INT-094, PRM-102\)' \
  'p = OD + "ckan-donnees-quebec.json"; d = rj(p); d["author"] = "Luc Tremblay"; wj(p, d)'
case_fails natural-person-in-pushed-dataset 'names Jane Example, a natural person, in a pushed dataset \(INT-094, PRM-102\)' \
  'p = OD + "ckan-donnees-quebec.json"; d = rj(p); d["notes"] = d["notes"] + " Contact: Jane Example."; wj(p, d)'
case_fails author-identity-read-back 'read back author.name, which is not a declared readable field: no author identity leaves the platform \(INT-102\)' \
  'd = rj(DC + D); d["contributionReads"][0]["fieldsRead"].append("author.name"); wj(DC + D, d)'
case_fails author-undeclared-field 'read back creator.publicName, which is not a declared readable field: no author identity leaves the platform \(INT-102\)' \
  'd = rj(DC + D); d["contributionReads"][0]["fieldsRead"].append("creator.publicName"); wj(DC + D, d)'
case_fails author-identity-in-exchange 'read back author.nickname, which is not a declared readable field: no author identity leaves the platform \(INT-102\)' \
  'd = rj(DC + D); ex(d, 1)["forwardedKeys"].append("author.nickname"); wj(DC + D, d)'
case_fails trigger-forwards-undeclared-key 'trigger .* forwarded mother.nationalId, which is not a declared forwardable key: only the ids of INT-072 travel \(INT-072, INT-074\)' \
  'd = rj(CR + D); ex(d, 2)["forwardedKeys"].append("mother.nationalId"); wj(CR + D, d)'
case_fails trigger-payload-stored-whole 'trigger .* forwarded declaration, which is not a declared forwardable key: only the ids of INT-072 travel \(INT-072, INT-074\)' \
  'd = rj(CR + D); ex(d, 2)["forwardedKeys"].append("declaration"); wj(CR + D, d)'
case_fails event-actor-is-a-name 'data.actor.actorId does not match the pattern of the schema \(INT-004, API-103\)' \
  'p = NG + "events/message-sent.json"; e = rj(p); e["data"]["actor"]["actorId"] = "Prénom Exemple"; wj(p, e)'
case_fails event-holds-name 'holds a name: events hold ids, codes and instants only \(API-102\)' \
  'p = NG + "events/message-sent.json"; e = rj(p); e["data"]["providerId"] = "Jane Example"; wj(p, e)'
case_fails event-without-actor 'data.actor is required by the schema' \
  'p = NG + "events/message-sent.json"; e = rj(p); del e["data"]["actor"]; wj(p, e)'

# Review focus 4: a pin that is not a pin.
case_fails pin-short-commit 'the commit is not a full forty-character lower-case hash \(INT-011\)' \
  'p = "adapters/notify.yaml"; y = ry(p); y["pins"][0]["commit"] = "6c37da8bae0d"; wy(p, y)'
case_fails pin-latest 'names a floating reference instead of a tag or a commit \(INT-011\)' \
  'p = "adapters/json-forms.yaml"; y = ry(p); y["pins"][0]["tag"] = "latest"; wy(p, y)'
case_fails pin-no-date 'dateRead is missing \(INT-011\)' \
  'p = "adapters/odk.yaml"; y = ry(p); del y["pins"][0]["dateRead"]; wy(p, y)'
case_fails pin-page-disagrees 'the en page does not quote the tag v3.9.1 \(INT-011\)' \
  'p = "adapters/json-forms.yaml"; y = ry(p); y["pins"][0]["tag"] = "v3.9.1"; wy(p, y)'
case_fails adapter-unknown-pin 'names the pin govuk-notify-v3, which no pin file holds \(INT-011\)' \
  'd = rj(NG + D); d["adapters"][0]["pinRef"] = "govuk-notify-v3"; wj(NG + D, d)'
case_fails adapter-pin-of-other-target 'claims notify with a pin of json-forms \(INT-011\)' \
  'd = rj(NG + D); d["adapters"][0]["pinRef"] = "jsonforms"; wj(NG + D, d)'
case_fails pin-license-outside-list 'the license MIT-0 is not in the fixed list \(INT-011\)' \
  'p = "adapters/odk.yaml"; y = ry(p); y["pins"][0]["license"] = "MIT-0"; wy(p, y)'

# Review focus 5: a status replaced instead of mapped.
case_fails status-description-stored 'stores the display text .In transit. as the status \(INT-022\)' \
  'd = rj(NG + D); d["notificationStatusReads"][0]["productStatus"] = "In transit"; wj(NG + D, d)'
case_fails mapped-value-off-table 'maps delivered onto pending, while the table gives delivered \(INT-016\)' \
  'd = rj(NG + D); ex(d, 2)["mappedValue"] = "pending"; wj(NG + D, d)'
case_fails mapped-value-without-product-status 'carries a mapped value with no product status beside it \(INT-016\)' \
  'd = rj(NG + D); del ex(d, 2)["productStatus"]; wj(NG + D, d)'
case_fails fee-status-replaced-by-succ 'maps succ onto succ, which is not a value of PaymentStatus: a product word never replaces an FPSOT value \(INT-016\)' \
  'p = "adapters/benefits-status-mapping.yaml"; y = ry(p); y["statusMappings"][0]["rows"][2]["fpsotValue"] = "succ"; wy(p, y)'
case_fails request-succ-finishes-payment 'maps the acknowledgment word succ onto the finished FEE status success: an acknowledgment is not a payment outcome \(INT-083, FEE-042\)' \
  'p = "adapters/benefits-status-mapping.yaml"; y = ry(p); y["statusMappings"][0]["rows"][2]["fpsotValue"] = "success"; wy(p, y)'
case_fails search-sets-payment-status 'sets a payment status from /registry/txn/status: only a disbursement transaction status read maps onto FEE \(INT-083\)' \
  'd = rj(BF + D); d["adapters"][0]["statusMappingRef"] = "dci-disbursement-status"; ex(d, 2)["mappedValue"] = "submitted"; wj(BF + D, d)'
case_fails disburse-ack-sets-payment-status 'is a callback-received and carries a mapped value: the status is set from the re-read only \(INT-012, INT-016\)' \
  'd = rj(BF + D); ex(d, 4)["mappedValue"] = "submitted"; wj(BF + D, d)'
case_fails letter-status-off-table 'holds the product status .returned., which the mapping does not know \(INT-016\)' \
  'd = rj(NG + D); d["notificationStatusReads"][0]["productStatus"] = "returned"; wj(NG + D, d)'
case_fails revision-state-off-table 'holds the version status .revision., which the mapping does not know \(INT-016\)' \
  'd = rj(DN + D); d["formReads"][0]["productVersionStatus"] = "revision"; wj(DN + D, d)'
case_fails dossier-state-replaced 'maps en_instruction onto en_instruction, which is not a value of FileState: a product word never replaces an FPSOT value \(INT-016\)' \
  'p = "adapters/demarche-numerique-status-mapping.yaml"; y = ry(p); y["statusMappings"][0]["rows"][1]["fpsotValue"] = "en_instruction"; wy(p, y)'
case_fails submission-state-off-table 'maps en_instruction onto decided, while the table gives in-review \(INT-052\)' \
  'd = rj(DN + D); d["submissionReads"][0]["mappedFileState"] = "decided"; wj(DN + D, d)'

# Review focus 6: a lossy transform not declared.
case_fails lossy-without-unsupported-list 'transforms with loss and declares no unsupported list \(INT-061\)' \
  'd = rj(OK + D); del d["adapters"][0]["unsupportedFeatures"]; wj(OK + D, d)'
case_fails dropped-elements-unnamed 'dropped 2 elements and names 0 of them: each dropped field is named \(INT-045, INT-051, INT-061\)' \
  'd = rj(OK + D); del d["formReads"][0]["unsupportedElements"]; wj(OK + D, d)'
case_fails dropped-elements-half-named 'dropped 2 elements and names 1 of them: each dropped field is named \(INT-045, INT-051, INT-061\)' \
  'd = rj(OK + D); d["formReads"][0]["unsupportedElements"] = ["relevant: photo"]; wj(OK + D, d)'
case_fails mapped-count-off-schema 'says 5 mapped elements while the schema holds 3 properties \(INT-040, INT-051, INT-060\)' \
  'd = rj(OK + D); d["formReads"][0]["mappedCount"] = 5; d["formReads"][0]["elementCount"] = 7; wj(OK + D, d)'
case_fails required-flag-dropped 'dropped or added a required flag: the schema requires \[\] while the product requires \[.e1., .e2.\] \(INT-040, INT-051, INT-060, APP-023\)' \
  'd = rj(GC + D); d["formDefinitions"][0]["schema"]["required"] = []; wj(GC + D, d)'
case_fails required-flags-not-kept 'keeps no required flags of the product \(INT-040, INT-051, INT-060\)' \
  'd = rj(GC + D); del d["formReads"][0]["productRequired"]; wj(GC + D, d)'
case_fails answer-map-not-one-to-one 'maps two product ids onto one question id, or one product id twice: the derivation is not one to one \(INT-040, INT-051, INT-060\)' \
  'd = rj(OK + D); d["submissionReads"][0]["answerMap"][1]["questionId"] = "permitNumber"; wj(OK + D, d)'
case_fails answer-map-missing 'pairs no question id with its product id \(INT-040, INT-051, INT-060\)' \
  'd = rj(DN + D); del d["submissionReads"][0]["answerMap"]; wj(DN + D, d)'
case_fails draft-07-default-on-2020-12 'renders a 2020-12 schema with Ajv, the draft-07 default \(INT-030\)' \
  'd = rj(JF + D); d["rendererConfigurations"][0]["ajvClass"] = "Ajv"; wj(JF + D, d)'
case_fails renderer-strict-true 'does not set strict false with ajv-formats \(INT-030\)' \
  'd = rj(JF + D); d["rendererConfigurations"][0]["ajvStrict"] = True; wj(JF + D, d)'
case_fails unevaluated-not-declared 'renders a schema with unevaluatedProperties and does not list it as validated, not rendered \(INT-033\)' \
  'd = rj(JF + D); d["rendererConfigurations"][0]["validatedNotRendered"] = ["prefixItems"]; wj(JF + D, d)'
case_fails draft-read-as-published 'reads a draft version as published \(INT-040, INT-060\)' \
  'd = rj(OK + D); d["formReads"][0]["productVersionStatus"] = "draft"; wj(OK + D, d)'
case_fails md5-as-integrity 'uses the product field attachments\[0\].md5 as its integrity check \(INT-044\)' \
  'd = rj(GC + D); s = d["submissionReads"][0]; s["productFields"][1]["value"] = s["integrity"]["value"]; wj(GC + D, d)'
case_fails md5-as-algorithm 'is not a value of IntegrityAlgorithm' \
  'd = rj(GC + D); d["submissionReads"][0]["integrity"]["algorithm"] = "MD5"; wj(GC + D, d)'

# Review focus 7: a legal or eligibility point in the core, and an unverified mark.
case_fails unasserted-license-verified 'says that an unasserted license was verified \(INT-011\)' \
  'p = "adapters/open-data.yaml"; y = ry(p); y["pins"][0]["licenseVerified"] = True; wy(p, y)'

# Review focus 8: one credential for two jobs.
case_fails notifier-holds-accept 'is a notifier and holds record.action.accept or record.action.reject: one client per direction \(INT-073\)' \
  'd = rj(CR + D); d["adapters"][0]["scopes"].append("record.action.accept[event=birth]"); wj(CR + D, d)'
case_fails one-credential-two-directions 'shares the credential secret-store://opencrvs/notifier-client with another direction or target: one credential per direction and per target \(INT-014\)' \
  'd = rj(CR + D); d["adapters"][2]["credentialRef"] = d["adapters"][0]["credentialRef"]; wj(CR + D, d)'
case_fails decidim-admin-credential-for-reads 'reads with API credentials that carry administrative permissions: one credential for two jobs \(INT-100\)' \
  'd = rj(DC + D); d["adapters"][1]["credentialKind"] = "api-credentials"; wj(DC + D, d)'
case_fails signature-profile-missing 'declares no signature profile or no JWKS address \(INT-081\)' \
  'd = rj(BF + D); del d["adapters"][1]["signatureProfile"]; wj(BF + D, d)'
case_fails confirm-client-holds-read 'holds a confirming scope beside another scope: the confirming client holds nothing else \(INT-072, INT-073\)' \
  'd = rj(CR + D); d["adapters"][3]["scopes"].append("record.read[event=birth]"); wj(CR + D, d)'
case_fails confirm-client-notifies 'holds a confirming scope beside another scope: the confirming client holds nothing else \(INT-072, INT-073\)' \
  'd = rj(CR + D); d["adapters"][3]["scopes"].append("record.notify[event=birth]"); wj(CR + D, d)'
case_fails push-with-sysadmin-token 'is pushed with a sysadmin token: the token of a dedicated editor user of the organization, never a sysadmin \(INT-095\)' \
  'd = rj(OD + D); d["datasetPublications"][1]["portalUserRole"] = "sysadmin"; wj(OD + D, d)'
case_fails app-user-key-for-read 'reads forms with an app user key, which reaches the form list and the submission endpoint only \(INT-060\)' \
  'd = rj(OK + D); d["adapters"][0]["credentialKind"] = "app-user-key"; wj(OK + D, d)'
case_fails credential-ref-missing 'names no credential reference \(INT-014\)' \
  'd = rj(NG + D); del d["adapters"][0]["credentialRef"]; wj(NG + D, d)'

# Open data: push and description.
case_fails package-update 'calls package_update, which drops the fields it does not send \(INT-095\)' \
  'd = rj(OD + D); d["datasetPublications"][1]["actions"] = ["package_show", "package_update"]; wj(OD + D, d)'
case_fails patch-without-show 'patches without a package_show first \(INT-095\)' \
  'd = rj(OD + D); d["datasetPublications"][1]["actions"] = ["package_patch"]; wj(OD + D, d)'
case_fails frequency-plain-literal 'dct:accrualPeriodicity is not a frequency authority URI \(INT-092\)' \
  'p = OD + "permits-export.ttl"; wt(p, rt(p).replace("dct:accrualPeriodicity <http://publications.europa.eu/resource/authority/frequency/DAILY>", "dct:accrualPeriodicity \"daily\""))'
case_fails portal-code-missing 'is pushed with no portal frequency code beside the URI: a plain literal alone is not enough \(INT-092, INT-096\)' \
  'd = rj(OD + D); del d["datasetPublications"][1]["portalFrequencyCode"]; wj(OD + D, d)'
case_fails portal-code-off-crosswalk 'carries the portal code P1M, while the crosswalk gives P1D for open-canada \(INT-096\)' \
  'd = rj(OD + D); d["datasetPublications"][2]["portalFrequencyCode"] = "P1M"; p = OD + "ckan-open-canada.json"; c = rj(p); c["frequency"] = "P1M"; wj(p, c); wj(OD + D, d)'
case_fails federal-missing-fr-literal 'notes_translated lacks an en or an fr text for the federal portal \(INT-097\)' \
  'p = OD + "ckan-open-canada.json"; c = rj(p); del c["notes_translated"]["fr"]; wj(p, c)'
case_fails federal-publication-one-language 'is pushed to the federal portal without both en and fr \(INT-097\)' \
  'd = rj(OD + D); d["datasetPublications"][2]["languages"] = ["en"]; wj(OD + D, d)'
case_fails pushed-dataset-no-uri 'carries the portal code only, with no frequency authority URI beside it \(INT-092\)' \
  'p = OD + "ckan-donnees-quebec.json"; c = rj(p); c["extras"] = [x for x in c["extras"] if x["key"] != "dcat_accrual_periodicity_uri"]; wj(p, c)'
case_fails distribution-count-differs 'the number of distributions differs from the formats of the publication \(INT-092\)' \
  'd = rj(OD + D); d["datasetPublications"][0]["distributionFormats"] = ["CSV"]; wj(OD + D, d)'
case_fails space-created-by-adapter 'creates a space: the adapter posts proposals into an admin-created process only \(INT-101\)' \
  'd = rj(DC + D); ex(d, 0)["endpoint"] = "createParticipatoryProcess"; wj(DC + D, d)'
case_fails send-without-idempotency-key 'carries no reference, transaction id or idempotency key \(INT-013\)' \
  'd = rj(NG + D); del ex(d, 0)["idempotencyKey"]; wj(NG + D, d)'
case_fails model-ranges-bare-name 'ranges over ProfileDefaults, a bare name that each specification prefixes \(INT-004\)' \
  'p = "model/integrations.yaml"; wt(p, rt(p).replace("licenseVerified: {range: boolean,", "licenseVerified: {range: ProfileDefaults,"))'
case_fails model-redefines-shared-name 'the integrations model defines Verification, a name of an imported model \(INT-004\)' \
  'p = "model/integrations.yaml"; wt(p, rt(p).replace("\nenums:\n", "\nenums:\n  Verification:\n    permissible_values:\n      read: {}\n      to-be-verified: {}\n", 1))'

# Consolidation round: the sent status and the closure reasons of applications v0.3.0.
case_fails notify-sent-as-pending 'maps sent onto pending: the carrier accepted the message and no confirmation comes, which is sent under APP-087 \(INT-022, APP-087\)' \
  'p = "adapters/notify-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "sent"); r["fpsotValue"] = "pending"; wy(p, y)'
case_fails letter-received-delivered 'maps received onto delivered: the carrier accepted the message and no confirmation comes, which is sent under APP-087 \(INT-022, APP-087\)' \
  'p = "adapters/notify-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "received"); r["fpsotValue"] = "delivered"; wy(p, y)'
case_fails machine-status-refused 'machineStatus is not a slot of StatusMappingRow' \
  'p = "adapters/notify-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "sent"); r["machineStatus"] = "sent-unconfirmed"; wy(p, y)'
case_fails sans-suite-without-reasons 'maps sans_suite onto closed with no closure reason of APP-039 \(INT-016, APP-039\)' \
  'p = "adapters/demarche-numerique-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "sans_suite"); del r["closureReasons"]; wy(p, y)'
case_fails duplicate-mark-for-no-response 'lets MARK_AS_DUPLICATE close a file for no-response, which only a move out of information-requested gives \(INT-016, APP-039\)' \
  'p = "adapters/civil-registration-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "MARK_AS_DUPLICATE"); r["closureReasons"].append("no-response"); wy(p, y)'
# A product word that the pin can undo maps onto no final state; a row without a value refers or reads again (INT-016).
case_fails archive-maps-to-final-state 'maps ARCHIVE, which UNARCHIVE reverses in the pin, onto the final value closed \(INT-016\)' \
  'p = "adapters/civil-registration-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "ARCHIVE"); del r["referToStaff"]; r["fpsotValue"] = "closed"; r["closureReasons"] = ["inadmissible"]; wy(p, y)'
case_fails archive-final-without-reversed-by 'maps ARCHIVE, which UNARCHIVE reverses in the pin, onto the final value closed \(INT-016\)' \
  'p = "adapters/civil-registration-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "ARCHIVE"); del r["referToStaff"]; del r["reversedBy"]; r["fpsotValue"] = "closed"; r["closureReasons"] = ["inadmissible"]; wy(p, y)'
case_fails archive-neither-referred-nor-read 'gives ARCHIVE no FPSOT value and neither refers it to staff nor reads it again \(INT-016\)' \
  'p = "adapters/civil-registration-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "ARCHIVE"); del r["referToStaff"]; wy(p, y)'
case_fails reasons-on-open-row 'gives closure reasons to en_instruction, which does not map onto closed \(INT-016, APP-039\)' \
  'p = "adapters/demarche-numerique-status-mapping.yaml"; y = ry(p); r = next(r for r in y["statusMappings"][0]["rows"] if r["productStatus"] == "en_instruction"); r["closureReasons"] = ["abandoned"]; wy(p, y)'
case_fails sans-suite-read-without-reason 'maps onto closed with no closure reason \(INT-016, APP-039\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "closed"; wj(DN + D, d)'
case_fails sans-suite-read-as-duplicate 'closes for duplicate, which the row sans_suite does not allow \(INT-016, INT-052\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "closed"; s["mappedClosureReason"] = "duplicate"; wj(DN + D, d)'
case_fails reason-on-open-read 'carries a closure reason with the state in-review \(INT-016, APP-039\)' \
  'd = rj(DN + D); d["submissionReads"][0]["mappedClosureReason"] = "abandoned"; wj(DN + D, d)'
case_fails sans-suite-as-withdrawn 'maps sans_suite onto withdrawn, while the table gives closed \(INT-052\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "withdrawn"; wj(DN + D, d)'
case_fails model-defines-twice 'is defined twice, in this schema and in an import \(INT-004\)' \
  'p = "model/integrations.yaml"; wt(p, rt(p).replace("types:\n  CommitHash:", "types:\n  Uuid:\n    typeof: string\n    pattern: \"^.*$\"\n  CommitHash:"))'
case_fails crosswalk-code-off-portal 'gives P1D-ish, which is not a frequency code of open-canada \(INT-096\)' \
  'p = "adapters/open-data/frequency-crosswalk.yaml"; y = ry(p); y["frequencyMappings"][0]["rows"][2]["openCanadaCode"] = "P1D-ish"; wy(p, y)'
case_fails features-differ 'the English and French features differ in tags, scenarios or steps \(TST-032\)' \
  'p = "examples/features/fr/integrations.feature"; wt(p, rt(p).replace("@INT-012", "@INT-011", 1))'

# The reason and the basis of a sans_suite closing come from the closure code of the body, never from the
# free-text motivation; without a code the move goes to staff, on record (INT-016, INT-052, APP-039).
case_fails sans-suite-reason-without-basis 'closes as abandoned with no closureBasis \(INT-016, APP-039\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "closed"; s["mappedClosureReason"] = "abandoned"; s["productClosureCode"] = "sans-suite-abandon"; wj(DN + D, d)'
case_fails sans-suite-closed-without-code 'closes the file with no closure code of the table of the body: the move goes to staff \(INT-016, INT-052\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "closed"; s["mappedClosureReason"] = "abandoned"; s["mappedClosureBasis"] = {"uri": "https://www.example.org/programme-aide/reglement#article-9"}; wj(DN + D, d)'
case_fails sans-suite-basis-not-of-its-code 'gives a closureBasis other than the one of the code sans-suite-hors-delai \(INT-016, INT-052\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "closed"; s["mappedClosureReason"] = "inadmissible"; s["productClosureCode"] = "sans-suite-hors-delai"; s["mappedClosureBasis"] = {"uri": "https://www.example.org/programme-aide/motivation"}; wj(DN + D, d)'
case_fails sans-suite-read-without-referral 'maps sans_suite onto no state and records no referral to staff \(INT-016\)' \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; del s["mappedFileState"]; wj(DN + D, d)'
case_fails closure-code-without-basis 'closure code sans-suite-abandon stands for abandoned with no closureBasis \(INT-052, APP-039\)' \
  'd = rj(DN + D); del d["closureCodings"][1]["closureBasis"]; wj(DN + D, d)'

# Changes that keep the examples valid.
case_passes callback-duplicate-recorded \
  'd = rj(NG + D); ex(d, 1)["outcome"] = "duplicate"; wj(NG + D, d)'
case_passes re-read-no-change \
  'd = rj(NG + D); ex(d, 2)["outcome"] = "no-change"; ex(d, 2)["stateChanged"] = False; wj(NG + D, d)'
case_passes webhook-inside-window \
  'd = rj(DN + D); ex(d, 0)["verificationDetail"]["timestampAgeSeconds"] = 299; wj(DN + D, d)'
case_passes international-sms-sent \
  'd = rj(NG + D); r = d["notificationStatusReads"][0]; r["productStatus"] = r["mappedStatus"] = "sent"; d["notifications"][0]["deliveryStatus"] = "sent"; wj(NG + D, d)'
case_passes dossier-classe-sans-suite-abandoned \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; s["mappedFileState"] = "closed"; s["mappedClosureReason"] = "abandoned"; s["productClosureCode"] = "sans-suite-abandon"; s["mappedClosureBasis"] = d["closureCodings"][1]["closureBasis"]; e = ex(d, 1); e["productStatus"] = "sans_suite"; e["mappedValue"] = "closed"; ex(d, 0)["productStatus"] = "sans_suite"; wj(DN + D, d)'
case_passes dossier-classe-sans-suite-uncoded-referred \
  'd = rj(DN + D); s = d["submissionReads"][0]; s["productState"] = "sans_suite"; del s["mappedFileState"]; s["referredToStaff"] = True; wj(DN + D, d)'
case_passes portal-push-create-then-patch \
  'd = rj(OD + D); d["datasetPublications"][1]["actions"] = ["scheming_dataset_schema_show", "package_show", "package_create", "package_show", "package_patch"]; wj(OD + D, d)'

if [ $fail -eq 0 ]; then
  echo "ok: the repository passes and every broken copy fails for its rule"
fi
exit $fail
