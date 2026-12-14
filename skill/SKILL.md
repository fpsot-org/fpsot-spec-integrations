---
name: fpsot-integrations
description: Adapter rules for FPSOT software that connects to an outside product. Use when writing or reviewing code that sends notifications through GC Notify or GOV.UK Notify, renders FPSOT forms with JSON Forms, reads forms and submissions from GC Forms, Démarche Numérique or ODK, notifies or receives triggers from OpenCRVS, exchanges with DCI or G2P Connect benefits systems, publishes exports as DCAT or pushes them to a CKAN portal, or posts to and reads from Decidim or Consul Democracy.
---

# FPSOT integrations

Summary of the FPSOT integrations specification. It adds no rules of its own.
The spec text in `spec/` wins on any difference. Each line cites its requirement ID.
The model is `model/integrations.yaml`; pins are in `adapters/`, status mappings beside them, portal profiles and the frequency crosswalk in `adapters/open-data/`; concept schemes are in `vocabularies/`, event schemas in `registry/events/`; `examples/check-examples.py` and `adapters/check-pins.py` check the examples and the pins.

Each line keeps the strength of its rule: "must" and "must not" are MUST and MUST NOT, "should" and "should not" are SHOULD and SHOULD NOT, "may" is MAY.

The collection is informative for every other FPSOT specification; its rules bind only an adapter that claims a page (INT-001). Other specs own the notification record (APP), the form definition and the sealed answers (APP), filings and extracts (REG), payment statuses (FEE), decision records (DEC), case tasks (CAS), exports (PRM, SRQ), concept schemes (VOC), secrets (SEC), seals (LOG) and events (API). Cite them; never redefine them.

## Scope, classes and pages

- The rules bind only an adapter that claims a page; such an adapter must meet the page and INT-010 to INT-019, and must state its pin (INT-001).
- Claim `adapter for <target>` among `notify`, `gc-forms`, `demarche-numerique`, `odk`, `civil-registration`, `benefits`, `open-data`, `consultations`, or `renderer for json-forms`; a profile may sit beside (INT-002).
- Never claim that an adapter, a product or a message meets a law; eligibility, residency, legal basis and license live in `jurisdictions/` (INT-003).
- Each page has five sections; the pinned version must agree with `adapters/<target>.yaml`; an adapter declaration is an `AdapterDeclaration`; the model never ranges over `ProfileDefaults`, `ProfileSource`, `Verification`, `JurisdictionCode` or `MonthDay`; events name an actor by opaque id and hold ids, codes and instants only (INT-004).

## Conventions

- The FPSOT service stays the system of record for the APP-087 record, the APP-020 answers and the LOG-010 copies; the product is never the only holder; the declaration says which record it serves (INT-010).
- Every target has a `TargetPin` with product, tag or `none`, full forty-character commit, date read, license and endpoints; never `latest` or a branch; the page quotes tag and commit (INT-011).
- A callback, receipt, webhook or trigger is a hint: verify in constant time what the product offers (body signature, or bearer token plus allow-list), then read the object again before recording anything; a callback alone changes nothing; a failed one is recorded as rejected (INT-012).
- Send with a stable reference or transaction id, store the returned id, read the reference before any resend; no personal information in the reference (INT-013).
- One credential per direction and per target, smallest scopes; a confirming credential never notifies or reads; secrets under SEC-020 to SEC-024, referenced by an opaque name (INT-014).
- Send only what the call needs: no answer, file or URL other than a full link of the body in a personalisation; no natural person in a dataset; no author identity out of a platform; forward a trigger payload by ids only (INT-015).
- Each status set has a `StatusMapping` onto one sibling enumeration; store the product status beside the mapped value; never replace the FPSOT value or store a display text (INT-016).
- Surface every owned label in English and French where the product has a language axis; else say so and take labels from the message catalog under LOC-020; list the languages surfaced (INT-017).
- Who may use a hosted product and where its data sits live in `jurisdictions/`; never in a rule; never refuse or accept a body on a page (INT-018).
- A page binds to the API at its pin, not to a hosted instance; a self-hosted copy satisfies the page; note the AGPL network clause for a body that embeds code (INT-019).

## Notify

- Declare `gc` or `govuk`; `ApiKey-v1` header for `gc`, HS256 bearer within thirty seconds for `govuk`; letters in `govuk` only, bulk and `scheduled_for` in `gc` only; use the shorter scheduling horizon (INT-020).
- Hold the channel the applicant chose and the APP-087 record; store the provider `id` at send time (INT-021).
- Map with `notify-status-mapping.yaml`: `created`, `sending`, `pending`, `pending-virus-check` to `pending`; `sent` to `pending` with `sent-unconfirmed`; `delivered` to `delivered`; `permanent-failure`, `technical-failure`, `virus-scan-failed` to `failed`; `temporary-failure` to `pending` with a re-read (INT-022).
- No answer, file or URL in `personalisation` except a full link of the body; refuse file attachments; no decision content (INT-023).
- Send with a `reference`; call `GET /v2/notifications?reference=` before any resend after a timeout (INT-024).
- Accept a callback only after a constant-time token compare, then `GET /v2/notifications/{id}`; a callback never sets a status; store `status`, never `status_description` (INT-025).
- Schedule APP-084 reminders yourself, not with `scheduled_for`; should try another channel after `permanent-failure`; keep the record past the provider retention (INT-026).

## JSON Forms

- Inject `Ajv2020` through the `ajv` prop with `strict: false` and `ajv-formats`; never the default validator for 2020-12 (INT-030).
- A UI schema may accompany the form and never changes acceptance; render without one when none exists (INT-031).
- Labels and errors from the message catalog through `i18n`, keyed `<question id>.label` and `<question id>.error.<keyword>` (INT-032).
- List the keywords validated but not rendered (`prefixItems`, `$dynamicRef`, `unevaluatedProperties`); carry `url` and `version` with the record; accessibility stays with the front end (INT-033).

## GC Forms

- Read `GET /forms/{formID}/template?version=` into a `FormDefinition`: one property per element keyed by a derived id that starts with a letter, `required` from `validation.required`; `DRAFT`, `PUBLISHED`, `SUPERSEDED` to `draft`, `active`, `retired`; keep `versionNumber` (INT-040).
- Private key in a secret store; new token at least every thirty minutes; one key per form or group of one body (INT-041).
- Decrypt the envelope, read `answers` by element id, seal under LOG-010, record the response `version`, SHA-256 each attachment (INT-042).
- Poll `.../submission/new`; confirm within the window (forty-five days at the pin) only after sealing; report unreadable responses with `.../problem` (INT-043).
- `checksum` and `md5` are opaque product fields, never an integrity check; SHA-256 only (INT-044).
- `titleEn` and `titleFr` as labels; declare unsupported element types; keep unknown elements as opaque answers (INT-045).

## Démarche Numérique

- GraphQL v2 with a read-only token scoped to the démarches read, addresses registered, token in a secret store (INT-050).
- Read `champDescriptors` into a `FormDefinition` with derived ids that start with a letter and `required` from the descriptor; declare unsupported descriptor types; a dossier keeps its revision (INT-051).
- Map `DossierState`: `en_construction` to `submitted`, `en_instruction` to `in-review`, `accepte` and `refuse` to `decided` with a DEC-040 record, `sans_suite` to `closed`; keep the product state beside (INT-052).
- Verify Standard Webhooks: HMAC-SHA256 over `webhook-id`, `webhook-timestamp` and the raw body, constant-time compare, five-minute window, then the `dossier` query; a webhook alone changes nothing (INT-053).
- Seal answers by `champDescriptorId`, SHA-256 attachments; French labels from the product, English from the catalog (INT-054).

## ODK

- Read `/versions/{version}.xml` and `/fields` into a `FormDefinition` whose version is `orx:version`; a draft never becomes `active`; map draft, published and closed to `draft`, `active`, `retired`; one session or app user key per direction (INT-060).
- Declare the lossy transform and publish the unsupported list (XPath constraints, `relevant`, `calculate`, repeats beyond a simple array); name each dropped field (INT-061).
- Poll submissions or OData; seal under LOG-010 by field name; SHA-256 attachments; `itext` translations as labels (INT-062).

## Civil registration

- Core 2.1.0 or later and a named country configuration release; read `GET /config`; never assume a universal schema (INT-070).
- Notifier with `record.notify` (and `record.create` when creating); `POST /events` then `POST /events/{eventId}/notify`, or `POST /events/notify`; `transactionId` is the file id or a derived UUID, stable across retries; store event `id`, `trackingId` and `registrationNumber` on the file (INT-071).
- Trigger receiver inside the country configuration forwards event id, action id, action type and tracking id only; answers 200, or 202 then accept or reject with a dedicated `record.action.accept` or `record.action.reject` client (INT-072).
- One client per direction: the notifier never holds `record.action.accept` or `record.action.reject`; the confirming client never holds `record.notify` or `record.create` (INT-073).
- Read `GET /events/{eventId}` with `record.read` before acting; a trigger payload alone changes nothing (INT-074).
- A reader may use DCI CRVS `/registry/sync/search`, declaring that the bridge targets a core older than 2.1 and verifying its JWKS (INT-075).
- Event to REG-021 record, action to filing, correction to correction filing; `registrationNumber` is the legal identifier, `trackingId` the file reference; seal under LOG-010; `en` and `fr` columns for every surfaced key (INT-076).

## Benefits

- Follow the pinned DCI and G2P Connect registry files for search, subscribe and notify; the G2P Connect files for disburse and mapper; declare the file and commit (INT-080).
- Declare the signature profile (Ed25519 envelope, RSA envelope or detached JWS); publish `/.well-known/jwks.json`; JWE optional; never accept an unverifiable message (INT-081).
- Treat `on-search`, `on-subscribe`, `on-status` and `notify` as hints: verify over the raw body, then read `/registry/txn/status` or the record; keep `rcvd`, `pdng`, `succ`, `rjct` beside the read (INT-082).
- Map disbursement status onto FEE-043: `rcvd` to `created`, `pdng` to `submitted`, `succ` to `success`, `rjct` to `failed`; never replace a FEE status; `succ` is not proof of funds (INT-083).
- OpenSPP: monthly tag, API v2 at `/api/v2/spp` with `X-API-Version: 2.0.0`, OAuth client credentials with `resource:action` scopes, external identifiers only, poll or DCI subscribe; should serve DCI when the FPSOT service is a registry (INT-084).
- OpenG2P: target the G2P Connect and DCI interfaces, never a product pin; detached JWS; tested-against releases as footnotes (INT-085).
- openIMIS: release of the pin with `api_fhir_r4` 1.11.2 and `social_protection` 1.6.3; FHIR R4 for insurance, GraphQL for social protection; `Subscription` then re-read; the 2022 guide is informative; keep sealed copies; AGPL network clause noted (INT-086).

## Open data

- Declare `dcat-feed`, `ckan-push` or both (INT-090).
- Feed at `/open-data/catalog.ttl` and `.jsonld` as DCAT-AP 3, Hydra paging, `modified_since`, valid against `dcat-ap-SHACL.ttl`; declared exports only (INT-091).
- One `dcat:Dataset` per export declaration with one distribution per format; license as IRI; frequency as an EU frequency URI through `refresh-frequencies`; `asOf` as `dct:modified`; last filing as `dcat:version` or `dct:issued`; grain and generalization in the description; `dct:conformsTo` the declaring rule (INT-092).
- Snapshot series as `dcat:DatasetSeries`; SKOS schemes as datasets with `dcat:version` from `owl:versionInfo`; decision rule releases one dataset per decision type (INT-093).
- No natural person; only the declared public view; no registry extract; contact point is a role (INT-094).
- Push: `scheming_dataset_schema_show` and `package_show` first, `package_create` once, then `package_patch` and `resource_patch`; never `package_update` or `resource_update`; token of the body as a portal organization; conformant when `package_create` succeeds with no manual edit (INT-095).
- Follow the portal profile of `portals.yaml`; frequency code from the crosswalk with the URI beside it; never guess an empty code (INT-096).
- Fluent portals get English and French; single-language portals get the language field; the feed tags every literal (INT-097).

## Consultations

- Decidim at `/api`; machine writes with `/api/sign_in` credentials in a secret store; participant reads with OAuth PKCE `api:read`, never the machine credentials; stay under the rate limit (INT-100).
- A consultation maps onto an admin-created process with a proposals component; post proposals with an idempotency key; never create a space, a process or a component (INT-101).
- Read back counts and published text only; never an author name, nickname, email or avatar; the nightly export under the same rule (INT-102).
- Record process, component and proposal ids on the DEC or CAS record; keep a copy of counts and results; `fr-CA` and `en` locales present; Consul Democracy read only, hand-off out of band (INT-103).
