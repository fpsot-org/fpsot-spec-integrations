#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Tests examples/check-examples.py and adapters/check-pins.py: the repository passes, and each
# broken copy fails for the reason that its case names. Each case copies the files that the check
# reads, breaks one rule, and expects the check to report that rule. When linkml-validate is on
# the PATH, the examples and the adapters data are also validated against the LinkML model. When
# pyshacl is importable, the DCAT example is validated against the DCAT-AP 3.0.1 shapes, which the
# test downloads from the pinned commit; otherwise it says so and skips that step.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
check="$here/examples/check-examples.py"
pins="$here/adapters/check-pins.py"
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if ! python3 -I "$check" "$here"; then
  echo "FAIL: the repository itself does not pass check-examples.py"; fail=1
fi
if ! python3 -I "$pins" "$here"; then
  echo "FAIL: the repository itself does not pass check-pins.py"; fail=1
fi

if command -v linkml-validate >/dev/null 2>&1; then
  for f in "$here"/examples/*/integrations.json; do
    if ! out=$(linkml-validate -s "$here/model/integrations.yaml" -C IntegrationsContainer "$f" 2>&1); then
      echo "FAIL: linkml-validate ${f#"$here"/}:"; echo "$out" | head -5; fail=1
    fi
  done
  for f in "$here"/adapters/*.yaml "$here"/adapters/open-data/*.yaml; do
    if ! out=$(linkml-validate -s "$here/model/integrations.yaml" -C IntegrationsContainer "$f" 2>&1); then
      echo "FAIL: linkml-validate ${f#"$here"/}:"; echo "$out" | head -5; fail=1
    fi
  done
  [ $fail -eq 0 ] && echo "ok: linkml-validate accepts the examples and the adapters data"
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

# Review focus 3: personal data leaving or entering.
case_fails personalisation-with-url 'carries a URL to tracking.example.net in personalisation link: only a full link on a domain of the body \(INT-023, APP-086\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"][2]["value"] = "https://tracking.example.net/r/abc"; wj(NG + D, d)'
case_fails personalisation-with-file 'carries a file in personalisation attachment \(INT-023, APP-085\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"].append({"key": "attachment", "value": "{\"file\": \"UEsDBBQ=\", \"filename\": \"decision.pdf\"}"}); wj(NG + D, d)'
case_fails personalisation-with-answer 'carries an answer in personalisation answer-income \(INT-023, APP-085\)' \
  'd = rj(NG + D); ex(d, 0)["personalisation"].append({"key": "answer-income", "value": "42000"}); wj(NG + D, d)'
case_fails natural-person-in-distribution 'names Prénom Exemple, a natural person, in a distribution \(INT-094, PRM-101\)' \
  'p = OD + "permits-export.ttl"; wt(p, rt(p).replace("Open data desk of the Example City", "Prénom Exemple"))'
case_fails natural-person-in-pushed-dataset 'names Jane Example, a natural person, in a pushed dataset \(INT-094, PRM-101\)' \
  'p = OD + "ckan-donnees-quebec.json"; d = rj(p); d["notes"] = d["notes"] + " Contact: Jane Example."; wj(p, d)'
case_fails author-identity-read-back 'read back author.name: no author identity leaves the platform \(INT-102\)' \
  'd = rj(DC + D); d["contributionReads"][0]["fieldsRead"].append("author.name"); wj(DC + D, d)'
case_fails author-identity-in-exchange 'read back author.nickname: no author identity leaves the platform \(INT-102\)' \
  'd = rj(DC + D); ex(d, 1)["forwardedKeys"].append("author.nickname"); wj(DC + D, d)'
case_fails trigger-payload-stored-whole 'trigger .* forwarded declaration: only ids and codes travel \(INT-074\)' \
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
case_fails dossier-state-replaced 'maps en_instruction onto en_instruction, which is not a value of FileState: a product word never replaces an FPSOT value \(INT-016\)' \
  'p = "adapters/demarche-numerique-status-mapping.yaml"; y = ry(p); y["statusMappings"][0]["rows"][1]["fpsotValue"] = "en_instruction"; wy(p, y)'
case_fails submission-state-off-table 'maps en_instruction onto decided, while the table gives in-review \(INT-052\)' \
  'd = rj(DN + D); d["submissionReads"][0]["mappedFileState"] = "decided"; wj(DN + D, d)'

# Review focus 6: a lossy transform not declared.
case_fails lossy-without-unsupported-list 'transforms with loss and declares no unsupported list \(INT-061\)' \
  'd = rj(OK + D); del d["adapters"][0]["unsupportedFeatures"]; wj(OK + D, d)'
case_fails dropped-elements-unnamed 'dropped 3 elements and names none of them \(INT-045, INT-051, INT-061\)' \
  'd = rj(OK + D); del d["formReads"][0]["unsupportedElements"]; wj(OK + D, d)'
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
  'd = rj(CR + D); d["adapters"][1]["credentialRef"] = d["adapters"][0]["credentialRef"]; wj(CR + D, d)'
case_fails decidim-admin-credential-for-reads 'reads with API credentials that carry administrative permissions: one credential for two jobs \(INT-100\)' \
  'd = rj(DC + D); d["adapters"][1]["credentialKind"] = "api-credentials"; wj(DC + D, d)'
case_fails signature-profile-missing 'declares no signature profile or no JWKS address \(INT-081\)' \
  'd = rj(BF + D); del d["adapters"][0]["signatureProfile"]; wj(BF + D, d)'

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
case_fails model-ranges-shared-name 'ranges over Verification, one of the five shared names \(INT-004\)' \
  'p = "model/integrations.yaml"; wt(p, rt(p).replace("licenseVerified: {range: boolean,", "licenseVerified: {range: Verification,"))'
case_fails model-defines-twice 'is defined twice, in this schema and in an import \(INT-004\)' \
  'p = "model/integrations.yaml"; wt(p, rt(p).replace("types:\n  CommitHash:", "types:\n  Uuid:\n    typeof: string\n    pattern: \"^.*$\"\n  CommitHash:"))'
case_fails crosswalk-code-off-portal 'gives P1D-ish, which is not a frequency code of open-canada \(INT-096\)' \
  'p = "adapters/open-data/frequency-crosswalk.yaml"; y = ry(p); y["frequencyMappings"][0]["rows"][2]["openCanadaCode"] = "P1D-ish"; wy(p, y)'
case_fails features-differ 'the English and French features differ in tags, scenarios or steps \(TST-032\)' \
  'p = "examples/features/fr/integrations.feature"; wt(p, rt(p).replace("@INT-012", "@INT-011", 1))'

# Changes that keep the examples valid.
case_passes callback-duplicate-recorded \
  'd = rj(NG + D); ex(d, 1)["outcome"] = "duplicate"; wj(NG + D, d)'
case_passes re-read-no-change \
  'd = rj(NG + D); ex(d, 2)["outcome"] = "no-change"; ex(d, 2)["stateChanged"] = False; wj(NG + D, d)'
case_passes webhook-inside-window \
  'd = rj(DN + D); ex(d, 0)["verificationDetail"]["timestampAgeSeconds"] = 299; wj(DN + D, d)'
case_passes portal-push-create-then-patch \
  'd = rj(OD + D); d["datasetPublications"][1]["actions"] = ["scheming_dataset_schema_show", "package_show", "package_create", "package_show", "package_patch"]; wj(OD + D, d)'

if [ $fail -eq 0 ]; then
  echo "ok: the repository passes and every broken copy fails for its rule"
fi
exit $fail
