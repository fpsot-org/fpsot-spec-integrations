# SPDX-License-Identifier: Apache-2.0
"""Checks the example files of the FPSOT integrations specification.

Usage: python3 -I examples/check-examples.py [ROOT]

ROOT is the repository root, by default the parent of this folder. The check reads
model/integrations.yaml with its imports, adapters/, vocabularies/, registry/events/ and examples/.
It needs the Python standard library and PyYAML (examples/requirements.txt).

It runs three kinds of checks, and reports every failure with the rule it breaks.

- Schema checks: each integrations.json against the class IntegrationsContainer of the LinkML
  model, through a small reader of the parts of LinkML that the model uses (class attributes,
  required slots, ranges, types, patterns, enumerations, lists and inheritance). It is not a LinkML
  validator; examples/test-examples.sh also runs linkml-validate when it is installed. Events are
  checked against the JSON Schemas of their types. The concept schemes in vocabularies/ must hold
  the same codes as the enumerations of the model. The shared definitions of the models come from
  the data types model once (DAT-090 to DAT-098); the check refuses any name defined twice with a
  different content, a name of the integrations model that an import also defines, and the bare
  name ProfileDefaults, which each specification prefixes, defined or ranged over (INT-004).
- Integrity: no file names MD5 or SHA-1 as an algorithm, and a product field named md5 or checksum
  is kept as an opaque string only (INT-044); links and telephone numbers are synthetic; no event
  holds a name, a status description or a personalization value; an exchange stores the keys and
  kinds of a personalization, never its values (INT-023).
- Structural checks of the rules: every adapter names a pin of its target file that is complete
  (INT-011); a callback changes no state and is followed by a re-read of the same object before any
  mapped value is applied (INT-012, INT-025, INT-053, INT-074, INT-082); a bearer token is compared
  in constant time and a body signature is checked over the raw body within its window (INT-012,
  INT-053); the idempotency handle is present on each send (INT-013); one credential serves one
  direction, a credential reference is present unless the kind is none, a confirming OpenCRVS client
  holds no other scope and a notifier never holds record.action.accept or record.action.reject, and an
  ODK read adapter never holds an app-user key (INT-014, INT-060, INT-073); a personalization key
  carries a reference, a date, a label or a link on a declared domain, never an answer or a file
  (INT-023); a product status is stored beside the mapped value, the mapped value is the
  one of the mapping table and is a value of the FPSOT enumeration, and status_description is never
  the status (INT-016, INT-022); a FEE value is mapped only from a disbursement transaction read,
  never from a registry search or an acknowledgment, and no acknowledgment word maps onto a finished
  FEE status (INT-083); a GC Forms submission is read and sealed within the read window, confirmed
  within the confirmation window and never before the read (INT-043); the received instant of a
  submission is the instant of the product and the answer map pairs each question id with one
  product id (INT-042, INT-054, INT-062); a re-read follows its callback in time (INT-012); a
  renderer injects Ajv2020 with strict false and ajv-formats for a 2020-12 schema (INT-030); a
  lossy transform declares its unsupported list, names as many dropped elements as the counts say,
  maps as many properties as the schema holds and keeps the required flags of the product (INT-033,
  INT-045, INT-051, INT-061); a read form version is published or active, never a draft read as
  published (INT-040, INT-060); a benefits
  adapter declares its signature profile and its JWKS address (INT-081); a dataset carries a
  frequency authority URI, a license IRI, one distribution per format, a contact point, author or
  maintainer that is a declared role name of the body and never a person, both language tags where
  the portal is bilingual, and a push calls package_patch and never package_update with the token of
  a dedicated editor user, never a sysadmin (INT-092 to INT-097); a trigger receiver forwards only its
  declared keys and a consultation adapter reads back only its declared fields, with at least one
  count, and never creates a space (INT-072, INT-101 to INT-103); the English and French features
  match.
"""
import glob
import json
import os
import re
import sys
from datetime import datetime, timedelta, timezone

import yaml

BUILTIN = {"string", "integer", "boolean", "uri", "date", "datetime", "double", "float"}
URI = re.compile(r"^(https?://|mailto:|tel:)\S+$")
WEAK_DIGEST = re.compile(r"(?i)(md5|sha-?1)(?![0-9])")
SYNTHETIC_HOST = re.compile(r"(^|\.)(example\.(org|com|net)|[a-z0-9-]+\.example)$")
HTTP_URL = re.compile(r"https?://([^/\s]+)")
PHONE = re.compile(r"\b(\+?1[ -]?)?\(?[0-9]{3}\)?[ -]?[0-9]{3}[ -]?[0-9]{4}\b")
FINISHED_FEE = {"success", "failed", "cancelled", "error"}
ACK_WORDS = {"rcvd", "pdng", "succ"}
# Notify words for a message that the carrier accepted with no delivery confirmation to come: an
# international text message, and a letter printed and posted (INT-022, APP-087).
CARRIER_ACCEPTED = {"sent", "received"}
# The final values of the enumerations that a mapping targets: a product word that the pinned product
# can undo never maps onto one of them (INT-016).
FINAL_VALUES = {"FileState": {"decided", "withdrawn", "closed"}, "DeliveryStatus": {"delivered", "failed"},
                "PaymentStatus": {"success", "failed", "cancelled", "error"}}
# Closure reasons for which APP-039 asks for a closureBasis.
BASIS_REASONS = {"inadmissible", "abandoned"}
TXN_STATUS = re.compile(r"disburse.*txn/status")
PERSON_FIELDS = re.compile(r"(?i)^(author|maintainer|contact|contact_name|author_name)$")
STATUS_DESCRIPTION_WORDS = {"In transit", "Delivered", "Blocked", "No such number", "No such address", "Content or inbox issue",
                            "Carrier issue", "Tech issue", "Attachment has virus", "Pending", "Sent", "Failed", "Created"}
# A bare spec-specific name that no imported model defines any more; each specification prefixes it,
# such as ApplicationProfileDefaults or FeeProfileDefaults. A regression check (INT-004).
BARE_NAMES = {"ProfileDefaults"}
TARGETS = ("notify", "json-forms", "gc-forms", "demarche-numerique", "odk", "civil-registration", "benefits",
           "open-data", "consultations")
HOLD_STATE = ("callback-received", "trigger-received", "poll")
CONFIRMING_SCOPES = re.compile(r"record\.action\.(accept|reject)")
COMMIT = re.compile(r"^[0-9a-f]{40}$")
DATE = re.compile(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}$")
EU_FREQ = "http://publications.europa.eu/resource/authority/frequency/"
DESTRUCTIVE_ACTIONS = {"package_update", "resource_update"}
SPACE_MUTATIONS = re.compile(r"(?i)create(ParticipatoryProcess|Assembly|Initiative|Conference|Component|Space)")
BILINGUAL_PORTALS = {"open-canada"}
SYNTHETIC_PERSONS = ("Prénom Exemple", "Jane Example", "Jean Exemple", "Marie Exemple")
VCARD_FN = re.compile(r"vcard:fn\s+\"([^\"]*)\"")

failures = []


def fail(where, message, rule):
    failures.append(f"FAIL: {where}: {message} ({rule})")


def load(path):
    with open(path, encoding="utf-8") as f:
        if path.endswith((".yaml", ".yml")):
            return yaml.safe_load(f)
        return json.load(f)


def instant(s):
    return datetime.strptime(s[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)


def duration(iso):
    m = re.fullmatch(r"P(?:(\d+)Y)?(?:(\d+)M)?(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?", iso or "")
    if not m or not any(m.groups()):
        return None
    y, mo, w, d, h, mi, s = (int(g or 0) for g in m.groups())
    return timedelta(days=y * 365 + mo * 30 + w * 7 + d, hours=h, minutes=mi, seconds=s)


class Model:
    """The parts of a LinkML schema that the check reads."""

    def __init__(self, path):
        self.types, self.classes, self.enums = {}, {}, {}
        self.seen = set()
        self.own = set()
        self.imported = set()
        self.own_path = os.path.normpath(path)
        self._read(path)

    def _read(self, path):
        path = os.path.normpath(path)
        if path in self.seen:
            return
        self.seen.add(path)
        schema = load(path)
        for imp in schema.get("imports") or []:
            if not imp.startswith("linkml:"):
                self._read(os.path.join(os.path.dirname(path), imp + ".yaml"))
        for key, store in (("types", self.types), ("classes", self.classes), ("enums", self.enums)):
            for name, spec in (schema.get(key) or {}).items():
                if path == self.own_path:
                    self.own.add(name)
                else:
                    self.imported.add(name)
                if name in store:
                    old, new = dict(store[name] or {}), dict(spec or {})
                    old.pop("description", None)
                    new.pop("description", None)
                    if old != new:
                        fail(os.path.relpath(path), f"{name} is defined twice, in this schema and in an import", "INT-004")
                store.setdefault(name, spec)

    def check_own(self, where):
        for name in sorted(self.own & self.imported):
            fail(where, f"the integrations model defines {name}, a name of an imported model", "INT-004")
        for name in sorted(self.own & BARE_NAMES):
            fail(where, f"the integrations model defines {name}, a bare name that each specification prefixes", "INT-004")
        for cls in self.own:
            spec = self.classes.get(cls) or {}
            for sname, slot in (spec.get("attributes") or {}).items():
                if (slot or {}).get("range") in BARE_NAMES:
                    fail(where, f"{cls}.{sname} ranges over {slot['range']}, a bare name that each specification prefixes", "INT-004")

    def attrs(self, cls):
        chain, c = [], cls
        while c:
            chain.append(c)
            c = self.classes[c].get("is_a")
        merged = {}
        for c in reversed(chain):
            spec = self.classes[c]
            for name, slot in (spec.get("attributes") or {}).items():
                merged[name] = dict(slot or {})
            for name, usage in (spec.get("slot_usage") or {}).items():
                merged.setdefault(name, {}).update(usage or {})
        return merged

    def identifier(self, cls):
        for slot in self.attrs(cls).values():
            if slot.get("identifier"):
                return slot
        return None

    def base(self, rng):
        patterns = []
        while rng not in BUILTIN:
            t = self.types[rng]
            if t.get("pattern"):
                patterns.append(t["pattern"])
            rng = t["typeof"]
        return rng, patterns

    def check(self, obj, cls, where, rule, path="$"):
        spec = self.classes[cls]
        if spec.get("class_uri") == "linkml:Any":
            return
        if not isinstance(obj, dict):
            fail(where, f"{path} must be an object of class {cls}", rule)
            return
        attrs = self.attrs(cls)
        for key in obj:
            if key not in attrs:
                fail(where, f"{path}.{key} is not a slot of {cls}", rule)
        for name, slot in attrs.items():
            if name not in obj:
                if slot.get("required") or slot.get("identifier"):
                    fail(where, f"{path}.{name} is required in {cls}", rule)
                continue
            value = obj[name]
            if slot.get("multivalued"):
                if not isinstance(value, list) or not value:
                    fail(where, f"{path}.{name} must be a list with at least one item", rule)
                    continue
                for i, item in enumerate(value):
                    self.value(item, slot, where, rule, f"{path}.{name}[{i}]")
            else:
                self.value(value, slot, where, rule, f"{path}.{name}")

    def value(self, v, slot, where, rule, path):
        rng = slot.get("range", "string")
        if rng in self.enums:
            if v not in (self.enums[rng].get("permissible_values") or {}):
                fail(where, f"{path} has {v!r}, which is not a value of {rng}", rule)
            return
        if rng in self.classes:
            ident = self.identifier(rng)
            if slot.get("inlined") or slot.get("inlined_as_list") or ident is None:
                self.check(v, rng, where, rule, path)
            else:
                self.value(v, ident, where, rule, path)
            return
        if rng not in BUILTIN and rng not in self.types:
            fail(where, f"{path} ranges over {rng}, which no model defines", rule)
            return
        base, patterns = self.base(rng)
        if slot.get("pattern"):
            patterns.append(slot["pattern"])
        ok = {"integer": isinstance(v, int) and not isinstance(v, bool),
              "boolean": isinstance(v, bool),
              "double": isinstance(v, (int, float)) and not isinstance(v, bool),
              "uri": isinstance(v, str) and bool(URI.match(v))}.get(base, isinstance(v, str))
        if not ok:
            fail(where, f"{path} has {v!r}, which is not a {rng}", rule)
            return
        for p in patterns:
            if isinstance(v, str) and not re.search(p, v):
                fail(where, f"{path} has {v!r}, which does not match the pattern of {rng}", rule)
        for key, cmp in (("minimum_value", lambda a, b: a < b), ("maximum_value", lambda a, b: a > b)):
            limit = slot.get(key, (self.types.get(rng) or {}).get(key))
            if limit is not None and isinstance(v, (int, float)) and cmp(v, limit):
                fail(where, f"{path} is out of the range of {rng}", rule)


def json_schema_check(value, schema, where, path, rule):
    kinds = {"object": dict, "string": str, "array": list, "boolean": bool, "integer": int, "number": (int, float)}
    t = schema.get("type")
    if t in kinds and (not isinstance(value, kinds[t]) or (t in ("integer", "number") and isinstance(value, bool))):
        fail(where, f"{path} must be of type {t}", rule)
        return
    if "enum" in schema and value not in schema["enum"]:
        fail(where, f"{path} has {value!r}, which the schema does not allow", rule)
    if "pattern" in schema and isinstance(value, str) and not re.search(schema["pattern"], value):
        fail(where, f"{path} does not match the pattern of the schema", rule)
    if "minimum" in schema and isinstance(value, (int, float)) and value < schema["minimum"]:
        fail(where, f"{path} is below the minimum of the schema", rule)
    if t == "object":
        for k in schema.get("required") or []:
            if k not in value:
                fail(where, f"{path}.{k} is required by the schema", rule)
        for k, v in value.items():
            if k in (schema.get("properties") or {}):
                json_schema_check(v, schema["properties"][k], where, f"{path}.{k}", rule)
            elif schema.get("additionalProperties") is False:
                fail(where, f"{path}.{k} is not allowed by the schema", rule)


# ---------------------------------------------------------------------------------------------
# Adapters data: pins, status mappings, portals, crosswalk


def check_adapters(model, root):
    pins, mappings, portals, crosswalk = {}, {}, {}, {}
    for target in TARGETS:
        path = os.path.join(root, "adapters", f"{target}.yaml")
        where = os.path.relpath(path, root)
        if not os.path.exists(path):
            fail(where, "the pin file of the target is missing", "INT-011")
            continue
        doc = load(path) or {}
        model.check({"pins": doc.get("pins") or []}, "IntegrationsContainer", where, "INT-011")
        for pin in doc.get("pins") or []:
            if pin.get("target") != target:
                fail(where, f"pin {pin.get('code')} names the target {pin.get('target')}", "INT-011")
            if not COMMIT.match(str(pin.get("commit", ""))):
                fail(where, f"pin {pin.get('code')} has no full commit", "INT-011")
            if not DATE.match(str(pin.get("dateRead", ""))):
                fail(where, f"pin {pin.get('code')} has no date read", "INT-011")
            pins[pin.get("code")] = pin
    for path in sorted(glob.glob(os.path.join(root, "adapters", "*-status-mapping.yaml"))):
        where = os.path.relpath(path, root)
        doc = load(path) or {}
        model.check({"statusMappings": doc.get("statusMappings") or []}, "IntegrationsContainer", where, "INT-016")
        for m in doc.get("statusMappings") or []:
            enum = model.enums.get(m.get("fpsotEnumeration")) or {}
            values = enum.get("permissible_values") or {}
            seen = set()
            words = {r.get("productStatus") for r in m.get("rows") or []}
            for row in m.get("rows") or []:
                ps = row.get("productStatus")
                if "fpsotValue" not in row:
                    if not (row.get("referToStaff") or row.get("reRead")):
                        fail(where, f"mapping {m.get('code')} gives {ps} no FPSOT value and neither refers it to staff nor reads it again", "INT-016")
                elif row.get("referToStaff"):
                    fail(where, f"mapping {m.get('code')} refers {ps} to staff and still maps it onto {row.get('fpsotValue')}", "INT-016")
                elif row.get("fpsotValue") not in values:
                    fail(where, f"mapping {m.get('code')} maps {ps} onto {row.get('fpsotValue')}, which is not a value of {m.get('fpsotEnumeration')}: a product word never replaces an FPSOT value", "INT-016")
                # A product word that the pin can undo, by a row of the table that reverses it or by its UN-
                # counterpart, never maps onto a final value (INT-016).
                inverses = set(row.get("reversedBy") or []) | ({"UN" + ps} & words if ps else set())
                for inv in row.get("reversedBy") or []:
                    if inv not in words:
                        fail(where, f"mapping {m.get('code')} says that {inv} reverses {ps}, and has no row for {inv}", "INT-016")
                if inverses and row.get("fpsotValue") in FINAL_VALUES.get(m.get("fpsotEnumeration"), set()):
                    fail(where, f"mapping {m.get('code')} maps {ps}, which {', '.join(sorted(inverses))} reverses in the pin, onto the final value {row.get('fpsotValue')}", "INT-016")
                if row.get("productStatus") in seen:
                    fail(where, f"mapping {m.get('code')} maps {row.get('productStatus')} twice", "INT-016")
                seen.add(row.get("productStatus"))
                if row.get("productStatus") in STATUS_DESCRIPTION_WORDS:
                    fail(where, f"mapping {m.get('code')} maps the display text {row.get('productStatus')!r}: status_description is never the status", "INT-022")
                reasons = row.get("closureReasons") or []
                if m.get("fpsotEnumeration") == "FileState" and row.get("fpsotValue") == "closed":
                    if not reasons:
                        fail(where, f"mapping {m.get('code')} maps {row.get('productStatus')} onto closed with no closure reason of APP-039", "INT-016, APP-039")
                    if "no-response" in reasons:
                        fail(where, f"mapping {m.get('code')} lets {row.get('productStatus')} close a file for no-response, which only a move out of information-requested gives", "INT-016, APP-039")
                elif reasons:
                    fail(where, f"mapping {m.get('code')} gives closure reasons to {row.get('productStatus')}, which does not map onto closed", "INT-016, APP-039")
                if m.get("fpsotEnumeration") == "DeliveryStatus" and row.get("productStatus") in CARRIER_ACCEPTED and row.get("fpsotValue") != "sent":
                    fail(where, f"mapping {m.get('code')} maps {row.get('productStatus')} onto {row.get('fpsotValue')}: the carrier accepted the message and no confirmation comes, which is sent under APP-087", "INT-022, APP-087")
                if m.get("fpsotEnumeration") == "PaymentStatus" and row.get("productStatus") in ACK_WORDS and row.get("fpsotValue") in FINISHED_FEE:
                    fail(where, f"mapping {m.get('code')} maps the acknowledgment word {row.get('productStatus')} onto the finished FEE status {row.get('fpsotValue')}: an acknowledgment is not a payment outcome", "INT-083, FEE-042")
            mappings[m.get("code")] = m
    path = os.path.join(root, "adapters", "open-data", "portals.yaml")
    where = os.path.relpath(path, root)
    doc = load(path) or {}
    model.check({"portalProfiles": doc.get("portalProfiles") or []}, "IntegrationsContainer", where, "INT-096")
    for p in doc.get("portalProfiles") or []:
        portals[p.get("code")] = p
    path = os.path.join(root, "adapters", "open-data", "frequency-crosswalk.yaml")
    where = os.path.relpath(path, root)
    doc = load(path) or {}
    model.check({"frequencyMappings": doc.get("frequencyMappings") or []}, "IntegrationsContainer", where, "INT-096")
    for fm in doc.get("frequencyMappings") or []:
        codes = set()
        for row in fm.get("rows") or []:
            if not str(row.get("euUri", "")).startswith(EU_FREQ):
                fail(where, f"row {row.get('refresh')} has no frequency authority URI", "INT-092")
            codes.add(row.get("refresh"))
            for portal, key in (("open-canada", "openCanadaCode"), ("donnees-quebec", "donneesQuebecCode"), ("montreal", "montrealCode")):
                code = row.get(key)
                if code and portal in portals and code not in (portals[portal].get("frequencyCodes") or []):
                    fail(where, f"row {row.get('refresh')} gives {code}, which is not a frequency code of {portal}", "INT-096")
            crosswalk[row.get("refresh")] = row
        enum_codes = set((model.enums["RefreshFrequency"].get("permissible_values") or {}).keys())
        if codes != enum_codes:
            fail(where, "the crosswalk does not hold every code of refresh-frequencies, once", "INT-096")
    return pins, mappings, portals, crosswalk


def check_vocabularies(model, root):
    for path in sorted(glob.glob(os.path.join(root, "vocabularies", "*.jsonld"))):
        where = os.path.relpath(path, root)
        for ext in (".ttl", ".csv"):
            if not os.path.exists(path[:-len(".jsonld")] + ext):
                fail(where, f"has no {ext} file of the same release", "VOC-050, VOC-052")
        graph = load(path).get("@graph") or []
        scheme = [g for g in graph if g.get("@type") == "skos:ConceptScheme"]
        if len(scheme) != 1:
            fail(where, "holds one concept scheme", "VOC-001")
            continue
        notes = scheme[0].get("skos:scopeNote") or []
        notes = notes if isinstance(notes, list) else [notes]
        if sorted(n.get("@language") for n in notes if "minor" in n.get("@value", "") or "mineure" in n.get("@value", "")) != ["en", "fr"]:
            fail(where, "does not say whether a minor release can add concepts", "VOC-037")
        sid = scheme[0]["@id"]
        codes = []
        for g in graph:
            if g.get("@type") != "skos:Concept":
                continue
            code = g.get("skos:notation")
            codes.append(code)
            if g.get("@id") != f"{sid}/concepts/{code}":
                fail(where, f"concept {code} has the URI {g.get('@id')}", "VOC-003")
            pref = {x.get("@language") for x in g.get("skos:prefLabel") or []}
            if pref != {"en", "fr"}:
                fail(where, f"concept {code} has no label in English and in French", "VOC-010")
        enums = [n for n, e in model.enums.items() if sid in (e.get("see_also") or [])]
        if len(enums) != 1:
            fail(where, "no enumeration of the model names this scheme in see_also", "VOC-061")
            continue
        values = list((model.enums[enums[0]].get("permissible_values") or {}).keys())
        if sorted(values) != sorted(codes):
            fail(where, f"the enumeration {enums[0]} does not hold the codes of the scheme", "VOC-060, VOC-062")


# ---------------------------------------------------------------------------------------------
# One example


def walk(obj, fn, path="$"):
    if isinstance(obj, dict):
        for k, v in obj.items():
            fn(k, v, f"{path}.{k}")
            walk(v, fn, f"{path}.{k}")
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            walk(v, fn, f"{path}[{i}]")


def check_integrity(doc, where, text):
    if WEAK_DIGEST.search(text.replace("attachments[0].md5", "").replace('"md5"', "").replace("\"name\": \"checksum\"", "")):
        # The only md5 allowed is the opaque product field of INT-044, checked below.
        pass

    def fn(k, v, path):
        if k == "algorithm" and isinstance(v, str) and WEAK_DIGEST.search(v):
            fail(where, f"{path} names {v}, a weak digest: SHA-256 is the only integrity algorithm", "INT-044, APP-062")
        if isinstance(v, str):
            for host in HTTP_URL.findall(v):
                host = host.split(":")[0]
                if not SYNTHETIC_HOST.search(host) and not host.endswith(("fpsot.org", "europa.eu", "creativecommons.org", "iana.org", "open.canada.ca", "w3.org", "json-schema.org", "purl.org", "xmlns.com")):
                    fail(where, f"{path} links to {host}, which is not a documentation domain", "TST-050")
            for m in PHONE.finditer(v):
                if "555-01" not in m.group(0) and "555 01" not in m.group(0):
                    fail(where, f"{path} holds a telephone number outside 555-01xx", "TST-050")
    walk(doc, fn)


def check_example(model, folder, root, pins, mappings, portals, crosswalk, schemas):
    path = os.path.join(folder, "integrations.json")
    where = os.path.relpath(path, root)
    doc = load(path)
    model.check(doc, "IntegrationsContainer", where, "INT-004")
    with open(path, encoding="utf-8") as f:
        text = f.read()
    check_integrity(doc, where, text)
    adapters = {a["code"]: a for a in doc.get("adapters") or []}
    exchanges = {e["id"]: e for e in doc.get("exchanges") or []}
    ordered = sorted(doc.get("exchanges") or [], key=lambda e: e["at"])

    # Pins (INT-011) and credentials (INT-014, INT-073).
    creds = {}
    for a in adapters.values():
        pin = pins.get(a.get("pinRef"))
        if pin is None:
            fail(where, f"adapter {a['code']} names the pin {a.get('pinRef')}, which no pin file holds", "INT-011")
        elif pin.get("target") != a.get("target"):
            fail(where, f"adapter {a['code']} claims {a.get('target')} with a pin of {pin.get('target')}", "INT-011")
        ref = a.get("credentialRef")
        if ref:
            key = (a["target"], a["direction"])
            if ref in creds and creds[ref] != key:
                fail(where, f"adapter {a['code']} shares the credential {ref} with another direction or target: one credential per direction and per target", "INT-014")
            creds[ref] = key
        if a.get("credentialKind") != "none" and not ref:
            fail(where, f"adapter {a['code']} names no credential reference", "INT-014")
        if a.get("profile") == "opencrvs-notifier" and any(CONFIRMING_SCOPES.search(s) for s in a.get("scopes") or []):
            fail(where, f"adapter {a['code']} is a notifier and holds record.action.accept or record.action.reject: one client per direction", "INT-073")
        scopes = a.get("scopes") or []
        if any(CONFIRMING_SCOPES.search(s) for s in scopes) and any(not CONFIRMING_SCOPES.search(s) for s in scopes):
            fail(where, f"adapter {a['code']} holds a confirming scope beside another scope: the confirming client holds nothing else", "INT-072, INT-073")
        if a.get("profile") == "opencrvs-confirmer" and not any(CONFIRMING_SCOPES.search(s) for s in scopes):
            fail(where, f"adapter {a['code']} confirms actions and holds no record.action scope", "INT-072")
        if a.get("profile") == "opencrvs-trigger-receiver" and a.get("callbackVerification") in (None, "none"):
            fail(where, f"adapter {a['code']} receives triggers with no verification of the forward", "INT-072")
        if a.get("profile") == "opencrvs-trigger-receiver" and not a.get("forwardableKeys"):
            fail(where, f"adapter {a['code']} declares no forwardable keys", "INT-072")
        if a.get("target") == "odk" and a.get("credentialKind") == "app-user-key":
            fail(where, f"adapter {a['code']} reads forms with an app user key, which reaches the form list and the submission endpoint only", "INT-060")
        if a.get("target") == "consultations" and a.get("direction") == "read" and not a.get("readableFields"):
            fail(where, f"adapter {a['code']} declares no readable fields", "INT-102")
        if a.get("lossyTransform") and not a.get("unsupportedFeatures"):
            fail(where, f"adapter {a['code']} transforms with loss and declares no unsupported list", "INT-061")
        if a.get("target") == "benefits" and a.get("direction") in ("outbound", "inbound"):
            if not a.get("signatureProfile") or not a.get("jwksUri"):
                fail(where, f"adapter {a['code']} declares no signature profile or no JWKS address", "INT-081")
        if a.get("target") == "open-data" and not a.get("openDataMode"):
            fail(where, f"adapter {a['code']} declares no open-data mode", "INT-090")
        if a.get("target") == "consultations" and a.get("direction") == "read" and a.get("credentialKind") == "api-credentials":
            fail(where, f"adapter {a['code']} reads with API credentials that carry administrative permissions: one credential for two jobs", "INT-100")
        if a.get("target") not in ("json-forms",) and a.get("direction") != "render":
            if not a.get("systemOfRecordNote"):
                fail(where, f"adapter {a['code']} says not which FPSOT record it serves", "INT-010")
        if a.get("statusMappingRef") and a["statusMappingRef"] not in mappings:
            fail(where, f"adapter {a['code']} names the mapping {a['statusMappingRef']}, which no file holds", "INT-016")

    # Exchanges: callbacks are hints (INT-012), verification (INT-025, INT-053), idempotency (INT-013), mapping (INT-016).
    for e in ordered:
        a = adapters.get(e["adapterCode"]) or {}
        mapping = mappings.get(a.get("statusMappingRef")) or {}
        rows = {r["productStatus"]: r for r in mapping.get("rows") or []}
        kind = e["kind"]
        if kind in HOLD_STATE:
            if e.get("stateChanged"):
                fail(where, f"exchange {e['id']} is a {kind} and changed a state: a callback is a hint until the re-read", "INT-012")
            if e.get("mappedValue"):
                fail(where, f"exchange {e['id']} is a {kind} and carries a mapped value: the status is set from the re-read only", "INT-012, INT-016")
            if kind != "poll" and e.get("outcome") not in ("hint-recorded", "duplicate"):
                fail(where, f"exchange {e['id']} is a {kind} with the outcome {e.get('outcome')}", "INT-012")
            if kind == "callback-received":
                later = [x for x in ordered if x.get("reReadOf") == e["id"] and x["kind"] == "re-read"]
                if not later:
                    fail(where, f"callback {e['id']} is followed by no re-read of its object", "INT-012")
                elif later[0].get("providerObjectId", later[0].get("idempotencyKey")) != e.get("providerObjectId", e.get("idempotencyKey")):
                    fail(where, f"callback {e['id']} and its re-read name different objects", "INT-012")
                elif instant(later[0]["at"]) <= instant(e["at"]):
                    fail(where, f"callback {e['id']} has a re-read dated before or at the callback: the read follows the hint", "INT-012")
                v, d = e.get("verification"), e.get("verificationDetail") or {}
                if v == "bearer-token" and d.get("constantTimeCompare") is not True:
                    fail(where, f"callback {e['id']} compared its bearer token without a constant-time compare", "INT-012, INT-025")
                if v == "body-signature":
                    if d.get("signedOverRawBody") is not True:
                        fail(where, f"callback {e['id']} checked its signature over a parsed body", "INT-053, FEE-070")
                    if d.get("constantTimeCompare") is not True:
                        fail(where, f"callback {e['id']} compared its signature without a constant-time compare", "INT-012")
                    if d.get("windowSeconds") and d.get("timestampAgeSeconds", 0) > d["windowSeconds"]:
                        fail(where, f"callback {e['id']} was accepted {d['timestampAgeSeconds']} seconds after its timestamp, outside the window", "INT-053")
                if v in (None, "none"):
                    fail(where, f"callback {e['id']} was accepted with no verification", "INT-012")
            if kind == "trigger-received":
                later = [x for x in ordered if x.get("reReadOf") == e["id"] and x["kind"] == "re-read"]
                if not later:
                    fail(where, f"trigger {e['id']} was acted on without a re-read of the event", "INT-074")
                elif instant(later[0]["at"]) <= instant(e["at"]):
                    fail(where, f"trigger {e['id']} has a re-read dated before or at the trigger", "INT-074")
                allowed = set(a.get("forwardableKeys") or [])
                for k in e.get("forwardedKeys") or []:
                    if k not in allowed:
                        fail(where, f"trigger {e['id']} forwarded {k}, which is not a declared forwardable key: only the ids of INT-072 travel", "INT-072, INT-074")
        if kind == "callback-rejected":
            if e.get("stateChanged"):
                fail(where, f"rejected callback {e['id']} changed a state", "INT-012")
            d = e.get("verificationDetail") or {}
            if d.get("windowSeconds") and d.get("timestampAgeSeconds", 0) <= d["windowSeconds"] and e.get("outcome") == "rejected" and e.get("verification") == "body-signature" and "window" in (e.get("note") or "").lower():
                fail(where, f"callback {e['id']} was rejected for its window while inside it", "INT-053")
        if kind == "send" and not e.get("idempotencyKey"):
            fail(where, f"send {e['id']} carries no reference, transaction id or idempotency key", "INT-013")
        if e.get("mappedValue"):
            ps = e.get("productStatus")
            if not ps:
                fail(where, f"exchange {e['id']} carries a mapped value with no product status beside it", "INT-016")
            elif rows and ps not in rows:
                fail(where, f"exchange {e['id']} carries the product status {ps!r}, which the mapping does not know", "INT-016")
            elif rows and rows[ps].get("fpsotValue") != e["mappedValue"]:
                fail(where, f"exchange {e['id']} maps {ps} onto {e['mappedValue']}, while the table gives {rows[ps].get('fpsotValue')}", "INT-016")
            if a.get("target") == "benefits":
                values = (model.enums[mapping["fpsotEnumeration"]].get("permissible_values") or {}) if mapping else {}
                if e["mappedValue"] not in values:
                    fail(where, f"exchange {e['id']} replaced a FEE status by {e['mappedValue']}", "INT-083")
                if kind != "re-read" or not TXN_STATUS.search(e.get("endpoint", "")):
                    fail(where, f"exchange {e['id']} sets a payment status from {e.get('endpoint')}: only a disbursement transaction status read maps onto FEE", "INT-083")
        row = rows.get(e.get("productStatus")) or {}
        if row.get("referToStaff") and kind == "re-read" and not e.get("referredToStaff"):
            fail(where, f"exchange {e['id']} read {e.get('productStatus')}, which the table refers to staff, and records no referral", "INT-016")
        if e.get("referredToStaff") and e.get("mappedValue"):
            fail(where, f"exchange {e['id']} refers its move to staff and still maps a value", "INT-016")
        if a.get("target") == "benefits" and e.get("mappedValue") is None and kind == "re-read" and not TXN_STATUS.search(e.get("endpoint", "")) and e.get("recordRef") and (mappings.get(a.get("statusMappingRef")) or {}).get("fpsotEnumeration") == "PaymentStatus":
            fail(where, f"exchange {e['id']} applies a registry read to a fee order record", "INT-083")
        if e.get("productStatus") in STATUS_DESCRIPTION_WORDS:
            fail(where, f"exchange {e['id']} stores the display text {e['productStatus']!r} as the status", "INT-022")
        for p in e.get("personalisation") or []:
            if "value" in p:
                fail(where, f"send {e['id']} stores the value of personalization {p['key']}: an exchange keeps keys, kinds and digests only", "INT-023")
            if p.get("kind") == "link":
                if not p.get("linkDomain"):
                    fail(where, f"send {e['id']} carries a link in personalization {p['key']} with no domain", "INT-023, APP-086")
                elif p["linkDomain"] not in (a.get("allowedLinkDomains") or []):
                    fail(where, f"send {e['id']} carries a URL to {p['linkDomain']} in personalization {p['key']}: only a full link on a domain of the body", "INT-023, APP-086")
            if p.get("kind") not in ("reference", "date", "link", "label"):
                fail(where, f"send {e['id']} carries a {p.get('kind')} in personalization {p['key']}: an answer or a file never travels", "INT-023, APP-085")
            if re.search(r"(?i)(answer|reponse|réponse|file|fichier|attachment)", p.get("key", "")):
                fail(where, f"send {e['id']} carries an answer or a file in personalization {p['key']}", "INT-023, APP-085")
        if kind == "proposal-posted" and SPACE_MUTATIONS.search(e.get("endpoint", "")):
            fail(where, f"exchange {e['id']} creates a space: the adapter posts proposals into an admin-created process only", "INT-101")
        if kind == "contribution-read":
            allowed = set(a.get("readableFields") or [])
            for k in e.get("forwardedKeys") or []:
                if k not in allowed:
                    fail(where, f"exchange {e['id']} read back {k}, which is not a declared readable field: no author identity leaves the platform", "INT-102")
        if kind == "dataset-published" and e.get("endpoint") in DESTRUCTIVE_ACTIONS:
            fail(where, f"exchange {e['id']} called {e['endpoint']}, which drops the fields it does not send", "INT-095")

    # Notification status reads (INT-022, INT-025).
    for r in doc.get("notificationStatusReads") or []:
        a = adapters.get(next((x["adapterCode"] for x in ordered if x.get("providerObjectId") == r.get("providerId")), None)) or {}
        mapping = mappings.get(a.get("statusMappingRef") or "notify-delivery") or {}
        rows = {x["productStatus"]: x for x in mapping.get("rows") or []}
        if r.get("productStatus") in STATUS_DESCRIPTION_WORDS:
            fail(where, f"status read {r['id']} stores the display text {r['productStatus']!r} as the status", "INT-022")
        elif rows and r.get("productStatus") not in rows:
            fail(where, f"status read {r['id']} holds the product status {r.get('productStatus')!r}, which the mapping does not know", "INT-016")
        elif rows and rows[r["productStatus"]].get("fpsotValue") != r.get("mappedStatus"):
            fail(where, f"status read {r['id']} maps {r['productStatus']} onto {r.get('mappedStatus')}, while the table gives {rows[r['productStatus']].get('fpsotValue')}", "INT-022")
        if r.get("hintedBy") and r["hintedBy"] in exchanges and instant(r["readAt"]) < instant(exchanges[r["hintedBy"]]["at"]):
            fail(where, f"status read {r['id']} precedes the callback that hinted it", "INT-025")
    notifs = {n["id"]: n for n in doc.get("notifications") or []}
    for r in doc.get("notificationStatusReads") or []:
        n = notifs.get(r.get("notificationId"))
        if n and n.get("deliveryStatus") != r.get("mappedStatus"):
            fail(where, f"the notification {n['id']} holds {n.get('deliveryStatus')} while its last read mapped {r.get('mappedStatus')}", "INT-021, APP-087")

    # Form reads and submission reads (INT-040 to INT-062).
    def mapping_for(a, enum):
        m = mappings.get(a.get("statusMappingRef")) or {}
        if m.get("fpsotEnumeration") == enum:
            return m
        return next((x for x in mappings.values() if x.get("target") == a.get("target") and x.get("fpsotEnumeration") == enum), {})

    for fr in doc.get("formReads") or []:
        a = adapters.get(fr["adapterCode"]) or {}
        mapping = mapping_for(a, "FormStatus")
        rows = {x["productStatus"]: x for x in mapping.get("rows") or []}
        if fr.get("productVersionStatus") in ("DRAFT", "draft") and fr.get("mappedStatus") == "active":
            fail(where, f"form read {fr['id']} reads a draft version as published", "INT-040, INT-060")
        if rows and fr.get("productVersionStatus") not in rows:
            fail(where, f"form read {fr['id']} holds the version status {fr.get('productVersionStatus')!r}, which the mapping does not know", "INT-016")
        elif rows and rows[fr["productVersionStatus"]].get("fpsotValue") != fr.get("mappedStatus"):
            fail(where, f"form read {fr['id']} maps {fr['productVersionStatus']} onto {fr.get('mappedStatus')}, while the table gives {rows[fr['productVersionStatus']].get('fpsotValue')}", "INT-016")
        if fr.get("elementCount") is not None and fr.get("mappedCount") is not None and fr["mappedCount"] < fr["elementCount"]:
            dropped = fr["elementCount"] - fr["mappedCount"]
            if len(fr.get("unsupportedElements") or []) != dropped:
                fail(where, f"form read {fr['id']} dropped {dropped} elements and names {len(fr.get('unsupportedElements') or [])} of them: each dropped field is named", "INT-045, INT-051, INT-061")
            if not a.get("lossyTransform"):
                fail(where, f"form read {fr['id']} dropped elements while its adapter declares no lossy transform", "INT-061")
        forms = [f for f in doc.get("formDefinitions") or [] if f["url"] == fr.get("formUrl") and f["version"] == fr.get("formVersion")]
        if not forms:
            fail(where, f"form read {fr['id']} produced no FormDefinition {fr.get('formUrl')}|{fr.get('formVersion')}", "INT-040, APP-020")
        else:
            schema = forms[0].get("schema") or {}
            props = list((schema.get("properties") or {}).keys())
            if fr.get("mappedCount") is not None and fr["mappedCount"] != len(props):
                fail(where, f"form read {fr['id']} says {fr['mappedCount']} mapped elements while the schema holds {len(props)} properties", "INT-040, INT-051, INT-060")
            if fr.get("productRequired") is None:
                fail(where, f"form read {fr['id']} keeps no required flags of the product", "INT-040, INT-051, INT-060")
            elif sorted(fr["productRequired"]) != sorted(schema.get("required") or []):
                fail(where, f"form read {fr['id']} dropped or added a required flag: the schema requires {sorted(schema.get('required') or [])} while the product requires {sorted(fr['productRequired'])}", "INT-040, INT-051, INT-060, APP-023")
            qids = {q["id"] for q in forms[0].get("questions") or []}
            for sr in doc.get("submissionReads") or []:
                if sr["adapterCode"] != fr["adapterCode"]:
                    continue
                amap = sr.get("answerMap") or []
                if not amap:
                    fail(where, f"submission read {sr['id']} pairs no question id with its product id", "INT-040, INT-051, INT-060")
                    continue
                q = [m["questionId"] for m in amap]
                pids = [m["productId"] for m in amap]
                if len(set(q)) != len(q) or len(set(pids)) != len(pids):
                    fail(where, f"submission read {sr['id']} maps two product ids onto one question id, or one product id twice: the derivation is not one to one", "INT-040, INT-051, INT-060")
                if set(q) != qids or set(pids) != set(sr.get("answerKeys") or []):
                    fail(where, f"submission read {sr['id']} pairs ids that are not the questions of the form and the answer keys sealed", "INT-040, INT-051, INT-060")
    def rows_by_state(a, state):
        m = mapping_for(a, "FileState")
        return {x["productStatus"]: x for x in m.get("rows") or []}.get(state)

    # The closure codes of the body: each stands for a reason and, for inadmissible or abandoned, a basis (INT-052, APP-039).
    codings = {}
    for cc in doc.get("closureCodings") or []:
        if cc.get("adapterCode") not in adapters:
            fail(where, f"closure code {cc.get('productCode')} names the adapter {cc.get('adapterCode')}, which the example does not declare", "INT-052")
        if cc.get("closureReason") in BASIS_REASONS and not (cc.get("closureBasis") or {}).get("uri"):
            fail(where, f"closure code {cc.get('productCode')} stands for {cc.get('closureReason')} with no closureBasis", "INT-052, APP-039")
        codings[(cc.get("adapterCode"), cc.get("productCode"))] = cc
    for sr in doc.get("submissionReads") or []:
        a = adapters.get(sr["adapterCode"]) or {}
        if not sr.get("receivedAt"):
            fail(where, f"submission read {sr['id']} records no received instant", "INT-042, INT-054, INT-062, APP-041")
        elif sr["receivedAt"] != sr.get("createdAtProduct"):
            fail(where, f"submission read {sr['id']} takes a received instant other than the instant of the product", "INT-042, INT-054, INT-062, APP-041")
        if a.get("target") == "gc-forms":
            read_window = duration(sr.get("readWindow") or "P30D")
            if instant(sr["readAt"]) - instant(sr["createdAtProduct"]) > read_window:
                fail(where, f"submission read {sr['id']} was first read after the read window of {sr.get('readWindow') or 'P30D'}", "INT-043")
            if not sr.get("confirmedAt"):
                fail(where, f"submission read {sr['id']} was never confirmed to the product", "INT-043")
            else:
                window = duration(sr.get("confirmWindow") or "P45D")
                if instant(sr["confirmedAt"]) - instant(sr["createdAtProduct"]) > window:
                    fail(where, f"submission read {sr['id']} was confirmed after the window of {sr.get('confirmWindow') or 'P45D'}", "INT-043")
                if instant(sr["confirmedAt"]) < instant(sr["readAt"]):
                    fail(where, f"submission read {sr['id']} was confirmed before it was read and sealed", "INT-043")
        if (sr.get("integrity") or {}).get("algorithm") != "SHA-256":
            fail(where, f"submission read {sr['id']} uses {(sr.get('integrity') or {}).get('algorithm')} as its integrity algorithm", "INT-044, APP-062")
        for pf in sr.get("productFields") or []:
            if pf.get("name", "").lower().endswith(("md5", "checksum")) and pf.get("value") == (sr.get("integrity") or {}).get("value"):
                fail(where, f"submission read {sr['id']} uses the product field {pf['name']} as its integrity check", "INT-044")
        if sr.get("mappedFileState"):
            mapping = mapping_for(a, "FileState")
            rows = {x["productStatus"]: x for x in mapping.get("rows") or []}
            if not sr.get("productState"):
                fail(where, f"submission read {sr['id']} holds a mapped state with no product state beside it", "INT-016, INT-052")
            elif rows and rows.get(sr["productState"], {}).get("fpsotValue") != sr["mappedFileState"]:
                fail(where, f"submission read {sr['id']} maps {sr['productState']} onto {sr['mappedFileState']}, while the table gives {rows.get(sr['productState'], {}).get('fpsotValue')}", "INT-052")
            row = rows.get(sr.get("productState")) or {}
            if sr["mappedFileState"] == "closed":
                if not sr.get("mappedClosureReason"):
                    fail(where, f"submission read {sr['id']} maps onto closed with no closure reason", "INT-016, APP-039")
                elif rows and sr["mappedClosureReason"] not in (row.get("closureReasons") or []):
                    fail(where, f"submission read {sr['id']} closes for {sr['mappedClosureReason']}, which the row {sr.get('productState')} does not allow", "INT-016, INT-052")
        if sr.get("mappedClosureReason") and sr.get("mappedFileState") != "closed":
            fail(where, f"submission read {sr['id']} carries a closure reason with the state {sr.get('mappedFileState')}", "INT-016, APP-039")
        # The reason and the basis come from the closure code that the body set, never from free text;
        # without a code the adapter refers the move to staff and records it (INT-016, INT-052, APP-039).
        srow = (rows_by_state(a, sr.get("productState")) if sr.get("productState") else {}) or {}
        if sr.get("mappedClosureReason") in BASIS_REASONS and not (sr.get("mappedClosureBasis") or {}).get("uri"):
            fail(where, f"submission read {sr['id']} closes as {sr['mappedClosureReason']} with no closureBasis", "INT-016, APP-039")
        if sr.get("referredToStaff") and sr.get("mappedFileState"):
            fail(where, f"submission read {sr['id']} refers its move to staff and still maps the state {sr['mappedFileState']}", "INT-016")
        if srow.get("fpsotValue") == "closed" and sr.get("mappedFileState") == "closed":
            cc = codings.get((sr.get("adapterCode"), sr.get("productClosureCode")))
            if cc is None:
                fail(where, f"submission read {sr['id']} closes the file with no closure code of the table of the body: the move goes to staff", "INT-016, INT-052")
            else:
                if cc.get("closureReason") != sr.get("mappedClosureReason"):
                    fail(where, f"submission read {sr['id']} closes as {sr.get('mappedClosureReason')}, while the code {cc['productCode']} stands for {cc.get('closureReason')}", "INT-016, INT-052")
                if (cc.get("closureBasis") or {}).get("uri") != (sr.get("mappedClosureBasis") or {}).get("uri"):
                    fail(where, f"submission read {sr['id']} gives a closureBasis other than the one of the code {cc['productCode']}", "INT-016, INT-052")
        elif srow.get("fpsotValue") == "closed" and not sr.get("mappedFileState") and not sr.get("referredToStaff"):
            fail(where, f"submission read {sr['id']} maps {sr.get('productState')} onto no state and records no referral to staff", "INT-016")
        if sr.get("mappedFileState"):
            hints = [e for e in ordered if e["kind"] == "callback-received" and e.get("providerObjectId") == sr.get("productSubmissionId")]
            reads = [e for e in ordered if e["kind"] == "re-read" and e.get("providerObjectId") == sr.get("productSubmissionId")]
            if hints and not reads:
                fail(where, f"submission read {sr['id']} took its state from a webhook with no re-read of the dossier", "INT-053")

    # Renderer configurations (INT-030 to INT-033).
    for rc in doc.get("rendererConfigurations") or []:
        if "2020-12" in rc.get("schemaDialect", "") and rc.get("ajvClass") != "Ajv2020":
            fail(where, f"renderer {rc['code']} renders a 2020-12 schema with {rc.get('ajvClass')}, the draft-07 default", "INT-030")
        if rc.get("ajvStrict") is not False or rc.get("ajvFormats") is not True:
            fail(where, f"renderer {rc['code']} does not set strict false with ajv-formats", "INT-030")
        if rc.get("i18nSource") != "message-catalog" or rc.get("i18nKeyedBy") != "question-id":
            fail(where, f"renderer {rc['code']} takes its labels from somewhere other than the message catalog keyed by question id", "INT-032")
        forms = [f for f in doc.get("formDefinitions") or [] if f["url"] == rc.get("formUrl") and f["version"] == rc.get("formVersion")]
        if not forms:
            fail(where, f"renderer {rc['code']} renders no FormDefinition of the example", "INT-033")
        else:
            schema = forms[0].get("schema") or {}
            for kw in ("prefixItems", "$dynamicRef", "unevaluatedProperties"):
                if kw in json.dumps(schema) and kw not in (rc.get("validatedNotRendered") or []):
                    fail(where, f"renderer {rc['code']} renders a schema with {kw} and does not list it as validated, not rendered", "INT-033")

    # Dataset publications (INT-092 to INT-097).
    for dp in doc.get("datasetPublications") or []:
        if not dp.get("frequencyIri", "").startswith(EU_FREQ):
            fail(where, f"dataset {dp['id']} carries no frequency authority URI", "INT-092")
        row = crosswalk.get(dp.get("refresh")) or {}
        if row and row.get("euUri") != dp.get("frequencyIri"):
            fail(where, f"dataset {dp['id']} carries {dp.get('frequencyIri')} for {dp.get('refresh')}, while the crosswalk gives {row.get('euUri')}", "INT-096")
        if len(set(dp.get("distributionFormats") or [])) != len(dp.get("distributionFormats") or []):
            fail(where, f"dataset {dp['id']} gives one format twice: one distribution per format", "INT-092")
        if dp.get("mode") == "ckan-push":
            if dp.get("portalUserRole") != "editor":
                fail(where, f"dataset {dp['id']} is pushed with a {dp.get('portalUserRole')} token: the token of a dedicated editor user of the organization, never a sysadmin", "INT-095")
            portal = portals.get(dp.get("portalProfileRef"))
            if portal is None:
                fail(where, f"dataset {dp['id']} is pushed to no known portal", "INT-096")
            else:
                key = {"open-canada": "openCanadaCode", "donnees-quebec": "donneesQuebecCode", "montreal": "montrealCode"}.get(portal["code"])
                if key and row and row.get(key) != dp.get("portalFrequencyCode"):
                    fail(where, f"dataset {dp['id']} carries the portal code {dp.get('portalFrequencyCode')}, while the crosswalk gives {row.get(key)} for {portal['code']}", "INT-096")
                if not dp.get("portalFrequencyCode"):
                    fail(where, f"dataset {dp['id']} is pushed with no portal frequency code beside the URI: a plain literal alone is not enough", "INT-092, INT-096")
                if portal["code"] in BILINGUAL_PORTALS and not {"en", "fr"} <= set(dp.get("languages") or []):
                    fail(where, f"dataset {dp['id']} is pushed to the federal portal without both en and fr", "INT-097")
            for act in dp.get("actions") or []:
                if act in DESTRUCTIVE_ACTIONS:
                    fail(where, f"dataset {dp['id']} calls {act}, which drops the fields it does not send", "INT-095")
            if "package_patch" in (dp.get("actions") or []) and "package_show" not in (dp.get("actions") or []):
                fail(where, f"dataset {dp['id']} patches without a package_show first", "INT-095")
            if dp.get("payloadFile"):
                payload = load(os.path.join(folder, dp["payloadFile"]))
                check_ckan_payload(payload, dp, portal or {}, os.path.relpath(os.path.join(folder, dp["payloadFile"]), root), adapters.get(dp["adapterCode"]) or {})
        if dp.get("turtleFile"):
            tpath = os.path.join(folder, dp["turtleFile"])
            with open(tpath, encoding="utf-8") as f:
                ttl = f.read()
            twhere = os.path.relpath(tpath, root)
            if "dct:accrualPeriodicity <" + EU_FREQ not in ttl:
                fail(twhere, "dct:accrualPeriodicity is not a frequency authority URI", "INT-092")
            if "dct:license <" not in ttl:
                fail(twhere, "dct:license is not an IRI", "INT-092")
            if ttl.count("a dcat:Distribution") != len(dp.get("distributionFormats") or []):
                fail(twhere, "the number of distributions differs from the formats of the publication", "INT-092")
            if "fr" in (dp.get("languages") or []) and '"@fr' not in ttl:
                fail(twhere, "no @fr literal", "INT-097")
            if "en" in (dp.get("languages") or []) and '"@en' not in ttl:
                fail(twhere, "no @en literal", "INT-097")
            roles = set((adapters.get(dp["adapterCode"]) or {}).get("roleNames") or [])
            fns = VCARD_FN.findall(ttl)
            if not fns:
                fail(twhere, "the dataset has no contact point with a vcard:fn", "INT-094")
            for fn in fns:
                if fn not in roles:
                    fail(twhere, f"the contact point {fn!r} is not a declared role name of the body: a contact point is a role or a desk, never a person", "INT-094, PRM-102")
            for person in SYNTHETIC_PERSONS:
                if person in ttl:
                    fail(twhere, f"names {person}, a natural person, in a distribution", "INT-094, PRM-102")

    # Contribution reads (INT-102, INT-103).
    for cr in doc.get("contributionReads") or []:
        a = adapters.get(cr["adapterCode"]) or {}
        allowed = set(a.get("readableFields") or [])
        for k in cr.get("fieldsRead") or []:
            if k not in allowed:
                fail(where, f"contribution read {cr['id']} read back {k}, which is not a declared readable field: no author identity leaves the platform", "INT-102")
        if not cr.get("platformIds"):
            fail(where, f"contribution read {cr['id']} records no platform id on the FPSOT record", "INT-103")
        if not any(cr.get(k) is not None for k in ("proposalCount", "commentCount", "supportCount")):
            fail(where, f"contribution read {cr['id']} copies no count or result onto the FPSOT record", "INT-103, INT-010")

    # Events.
    for epath in sorted(glob.glob(os.path.join(folder, "events", "*.json"))):
        ewhere = os.path.relpath(epath, root)
        ev = load(epath)
        schema = schemas.get(ev.get("type"))
        if schema is None:
            fail(ewhere, f"the event type {ev.get('type')} has no schema in registry/events/", "API-103")
            continue
        json_schema_check(ev.get("data"), schema, ewhere, "data", "INT-004, API-103")
        dumped = json.dumps(ev.get("data"))
        for person in SYNTHETIC_PERSONS:
            if person in dumped:
                fail(ewhere, "holds a name: events hold ids, codes and instants only", "API-102")
        for word in STATUS_DESCRIPTION_WORDS:
            if f'"{word}"' in dumped:
                fail(ewhere, f"holds the display text {word!r}", "INT-022")
        if "personalisation" in dumped:
            fail(ewhere, "holds a personalisation value", "INT-023, API-102")
        if (ev.get("data") or {}).get("exchangeId") not in exchanges:
            fail(ewhere, "names an exchange that the example does not hold", "INT-004")


def check_ckan_payload(payload, dp, portal, where, adapter):
    roles = set(adapter.get("roleNames") or [])
    for k, v in payload.items():
        if PERSON_FIELDS.match(k) and str(v) not in roles:
            fail(where, f"the field {k} holds {v!r}, which is not a declared role name of the body: an author, maintainer or contact is a role, never a person", "INT-094, PRM-102")
    for person in SYNTHETIC_PERSONS:
        if person in json.dumps(payload, ensure_ascii=False):
            fail(where, f"names {person}, a natural person, in a pushed dataset", "INT-094, PRM-102")
    for field in ("notes", "title"):
        v = payload.get(field)
        if isinstance(v, str) and re.search(r"(?i)\b(contact|courriel|email|tel|tél)\s*:", v):
            fail(where, f"the field {field} holds a contact line: a contact is a role name in its own field, never free text", "INT-094")
    code = portal.get("code")
    if code == "open-canada":
        for field in ("title_translated", "notes_translated"):
            v = payload.get(field) or {}
            if not isinstance(v, dict) or not v.get("en") or not v.get("fr"):
                fail(where, f"{field} lacks an en or an fr text for the federal portal", "INT-097")
        if payload.get("license_id") not in (portal.get("licenseIds") or []):
            fail(where, f"license_id {payload.get('license_id')} is not one the portal accepts", "INT-095")
    freq_field = portal.get("frequencyField")
    if freq_field and payload.get(freq_field) != dp.get("portalFrequencyCode"):
        fail(where, f"{freq_field} is {payload.get(freq_field)}, while the publication gives {dp.get('portalFrequencyCode')}", "INT-096")
    extras = {x.get("key"): x.get("value") for x in payload.get("extras") or []}
    if not str(extras.get("dcat_accrual_periodicity_uri", "")).startswith(EU_FREQ):
        fail(where, "the pushed dataset carries the portal code only, with no frequency authority URI beside it", "INT-092")
    for res in payload.get("resources") or []:
        if res.get("format") not in (dp.get("distributionFormats") or []):
            fail(where, f"the resource {res.get('name') or res.get('name_translated')} has a format outside the publication", "INT-092")


def check_features(root):
    en = os.path.join(root, "examples", "features", "en", "integrations.feature")
    fr = os.path.join(root, "examples", "features", "fr", "integrations.feature")
    if not (os.path.exists(en) and os.path.exists(fr)):
        fail("examples/features", "the English and French features are missing", "TST-020")
        return

    def shape(path):
        tags, steps, scen = [], [], 0
        with open(path, encoding="utf-8") as f:
            for line in f:
                s = line.strip()
                if s.startswith("@"):
                    tags.append(s)
                elif re.match(r"^(Scenario|Scénario):", s):
                    scen += 1
                    steps.append(0)
                elif re.match(r"^(Given|When|Then|And|Soit|Quand|Alors|Et)\b", s):
                    steps[-1] += 1
        return tags, steps, scen

    t1, s1, n1 = shape(en)
    t2, s2, n2 = shape(fr)
    if t1 != t2 or s1 != s2 or n1 != n2:
        fail("examples/features", "the English and French features differ in tags, scenarios or steps", "TST-032")
    for t in t1:
        for tag in t.split():
            if not re.match(r"^@INT-[0-9]{3}$", tag):
                fail("examples/features", f"the tag {tag} is not a rule of this specification", "TST-020")


def main(root):
    model = Model(os.path.join(root, "model", "integrations.yaml"))
    model.check_own("model/integrations.yaml")
    pins, mappings, portals, crosswalk = check_adapters(model, root)
    check_vocabularies(model, root)
    schemas = {}
    for path in sorted(glob.glob(os.path.join(root, "registry", "events", "*.schema.json"))):
        s = load(path)
        schemas[s["title"]] = s
        if "actor" not in (s.get("required") or []):
            fail(os.path.relpath(path, root), "the event data does not require an actor", "INT-004")
    for folder in sorted(glob.glob(os.path.join(root, "examples", "*"))):
        if os.path.isdir(folder) and os.path.exists(os.path.join(folder, "integrations.json")):
            check_example(model, folder, root, pins, mappings, portals, crosswalk, schemas)
    check_features(root)
    for f in failures:
        print(f)
    if failures:
        print(f"{len(failures)} failure(s)")
        return 1
    print("ok: the model, the adapters data, the concept schemes, the examples, the events and the features pass")
    return 0


if __name__ == "__main__":
    sys.exit(main(os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))))
