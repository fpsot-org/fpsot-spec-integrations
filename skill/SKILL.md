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

- The rules bind only an adapter that claims a page; such an adapter must meet the adapter rules of the page and INT-010 to INT-019, and must state its pin (INT-001).
- Claim `adapter for <target>` among `notify`, `gc-forms`, `demarche-numerique`, `odk`, `civil-registration`, `benefits`, `open-data`, `consultations`, or `renderer for json-forms`; a profile may sit beside (INT-002).
- Never claim that an adapter, a product or a message meets a law; take eligibility, residency, legal basis and license from `jurisdictions/`, never from a convention or a page rule (INT-003).
- Describe the adapter in an `AdapterDeclaration` that names a pin of `adapters/<target>.yaml`, the direction, the credential kind, the callback verification, the languages surfaced and the features dropped (INT-004). What the pages, the pin files and the model hold is informative text of the index page.

## Conventions

- Keep in the FPSOT service the APP-087 record, the LOG-010 copies and the sealed file version with its receipt of APP-037 and APP-040 to APP-042; never leave the product the only holder; the declaration says which record it serves (INT-010).
- Follow a pin of `adapters/<target>.yaml` and name it in the declaration; never `latest` or a branch; an adapter on another version says so and does not claim the pin (INT-011).
- A callback, receipt, webhook or trigger is a hint: verify in constant time what the product offers (a signature as the declared profile defines it, or bearer token plus allow-list), then read the object again, after the callback in time, before recording anything; a callback alone changes nothing; a failed one is recorded as rejected (INT-012).
- Send with a stable reference or transaction id, store the returned id, read the reference before any resend; no personal information in the reference (INT-013).
- One credential per direction and per target, smallest scopes; a confirming credential never notifies or reads; secrets under SEC-020, SEC-022 and SEC-023 with an owner and a rotation period, referenced by an opaque name unless the adapter holds none (INT-014).
- Send only what the call needs: no answer, file or URL other than a full link of the body in a personalisation; no natural person in a dataset under PRM-102 and SRQ-080; no author identity out of a platform; forward a trigger payload by ids only (INT-015).
- Apply the mapping table of the page to every product status; store the product status beside the mapped value; never replace the FPSOT value or store a display text; an unknown product word stays a gap of the table; a row onto `closed` lists the closure reasons of APP-039, record the one that the body coded and never infer one from free text, or leave the file and refer the move to staff (INT-016).
- Surface every owned label in English and French where the product has a language axis; else say so and take labels from the message catalog under LOC-020; list the languages surfaced (INT-017).
- Take who may use a hosted product and where its data sits from `jurisdictions/`; never refuse or accept a body on a page (INT-018).
- Follow the API at its pin, not a hosted instance; a self-hosted copy at the same API satisfies the page and may claim it; the declaration names the pin, which carries the license and whether it has a network-use clause (INT-019). Who that clause reaches is question 7 for counsel, not a rule.

## Notify

- Declare `gc` or `govuk`; `ApiKey-v1` header for `gc`, HS256 bearer within thirty seconds for `govuk`; letters in `govuk` only, bulk and `scheduled_for` in `gc` only; use the shorter scheduling horizon (INT-020).
- Hold the channel the applicant chose and the APP-087 record; store the provider `id` at send time (INT-021).
- Map with `notify-status-mapping.yaml`: `created`, `sending`, `pending`, `pending-virus-check` to `pending`; `sent` to `sent`; `delivered` to `delivered`; `permanent-failure`, `technical-failure`, `virus-scan-failed` to `failed`; `temporary-failure` to `pending` with a re-read; letters in `govuk`: `accepted` to `pending` with a re-read, `received` to `sent`, never `delivered`, `cancelled` and `validation-failed` to `failed` (INT-022).
- No answer, file or URL in `personalisation` except a full link on a domain of the body; record each key as reference, date, label or link with the domain of a link, never the value; refuse file attachments; no decision content (INT-023).
- Send with a `reference`; call `GET /v2/notifications?reference=` before any resend after a timeout (INT-024).
- Accept a callback only after a constant-time token compare, then `GET /v2/notifications/{id}`; a callback never sets a status; store `status`, never `status_description` (INT-025).
- Schedule APP-084 reminders yourself, not with `scheduled_for`; should try another channel after `permanent-failure`; keep the record past the provider retention (INT-026).

## JSON Forms

- Inject `Ajv2020` through the `ajv` prop with `strict: false` and `ajv-formats`; never the default validator for 2020-12, which does not know the dialect (INT-030).
- A UI schema may accompany the form and never changes acceptance; render without one when none exists (INT-031).
- Labels and errors from the message catalog through `i18n`, keyed `<question id>.label` and `<question id>.error.<keyword>` (INT-032).
- List the keywords validated but not rendered (`prefixItems`, `$dynamicRef`, `unevaluatedProperties`); carry `url` and `version` with the record; accessibility stays with the front end (INT-033).

## GC Forms

- Read `GET /forms/{formID}/template?version=` into a `FormDefinition`: one property per element keyed by a derived id that starts with a letter, `required` from `validation.required`; `DRAFT`, `PUBLISHED`, `SUPERSEDED` to `draft`, `active`, `retired`; keep `versionNumber`; derive ids one to one and keep the pairing; take purpose, profiles and the collection notice from an overlay of the body keyed by element id and refuse an element the overlay lacks (INT-040).
- Private key in a secret store; new token at least every thirty minutes; one key per form or group of one body (INT-041).
- Decrypt the envelope, read `answers` by element id, seal as a file version under APP-037 with a receipt under APP-040 to APP-042 in a LOG-010 format, receipt instant from the product `createdAt`, send the APP-043 acknowledgment unless the body records that the product did, record the response `version`, SHA-256 each attachment (INT-042).
- Poll `.../submission/new`; read and seal within thirty days of the product's receipt, confirm within forty-five and only after sealing; report unreadable responses with `.../problem` (INT-043).
- `checksum` and `md5` are opaque product fields, never an integrity check; SHA-256 only (INT-044).
- `titleEn` and `titleFr` as labels; declare unsupported element types; keep unknown elements as opaque answers (INT-045).

## Démarche Numérique

- GraphQL v2 with a read-only token scoped to the démarches read, addresses registered, token in a secret store; a separate write token used once for `webhookCreer` (INT-050).
- Read `champDescriptors` into a `FormDefinition` with derived ids that start with a letter and `required` from the descriptor; declare unsupported descriptor types; a dossier keeps its revision, and revision states map to `draft`, `active`, `retired`; ids one to one; purpose, profiles and notice from an overlay keyed by descriptor id (INT-051).
- Map `DossierState`: `en_construction` to `submitted`, `en_instruction` to `in-review`, `accepte` and `refuse` to `decided` with a DEC-040 record, `sans_suite` to `closed` with the closure reason `inadmissible` or `abandoned` and the `closureBasis` of the closure code that the body gave the dossier as a label or a private annotation, never read from the free-text `motivation`; no code of the `ClosureCoding` table, refer the move to staff and record `referredToStaff`; keep `sans_suite`, the `motivation` and the product state beside (INT-052, INT-055).
- Verify Standard Webhooks: HMAC-SHA256 over `webhook-id`, `webhook-timestamp` and the raw body with the base64 part of the `whsec_` secret, constant-time compare against any `v1,` signature of the header, five-minute window in both directions, then the `dossier` query; a webhook alone changes nothing (INT-053).
- Seal a file version by `champDescriptorId` under APP-037 with a receipt under APP-040 to APP-042, a new version on each `application_updated` while `en_construction` and a last one at `en_instruction`, receipt instant from the product, the product's own notice recorded as the APP-043 acknowledgment; SHA-256 attachments; French labels from the product, English from the catalog (INT-054).

## ODK

- Read `/versions/{version}.xml` and `/fields` into a `FormDefinition` whose version is `orx:version`; a draft never becomes `active`; map version states draft, published and superseded to `draft`, `active`, `retired`, form state kept beside and unmapped; a session of a dedicated web user with the Project Viewer role, never an app user key; ids one to one; purpose, profiles and notice from an overlay keyed by field name (INT-060).
- Declare the lossy transform and publish the unsupported list (XPath constraints, `relevant`, `calculate`, repeats beyond a simple array); name each dropped field (INT-061).
- Poll submissions or OData; seal a file version by field name under APP-037 with a receipt under APP-040 to APP-042 in a LOG-010 format, receipt instant from the server; SHA-256 attachments; `itext` translations as labels (INT-062).

## Civil registration

- Core 2.1.0 or later and a named country configuration release; read `GET /config`; never assume a universal schema (INT-070).
- Notifier with `record.notify` (and `record.create` when creating); `POST /events` then `POST /events/{eventId}/notify`, or `POST /events/notify`; `transactionId` is the file id or a derived UUID, stable across retries; store event `id`, `trackingId` and `registrationNumber` on the file (INT-071).
- Trigger receiver inside the country configuration forwards event id, action id, action type and tracking id only, declared as the forwardable keys, over mutual TLS or with a body signature, and holds no client; answers 200, or 202 and the confirmer accepts or rejects later (INT-072).
- One client per direction: the notifier never holds `record.action.accept` or `record.action.reject`; the confirmer holds those two and nothing else; the reader holds `record.read` and at most `record.search`; secrets under SEC-020, SEC-022 and SEC-023 (INT-073).
- The reader reads `GET /events/{eventId}` after the trigger in time and before any act; status and seal come from that read; a trigger payload alone changes nothing (INT-074).
- A reader through DCI CRVS `/registry/sync/search` claims the `dci-reader` profile and nothing of INT-070, declares that the bridge targets core 1.9 and that none exists for 2.1, and verifies its JWKS under INT-081 (INT-075).
- Event to register record, action to filing whose content never changes under REG-022, correction to correction filing under REG-027; `registrationNumber` is the legal identifier, `trackingId` the file reference; action type to file state by the table: `NOTIFY` `submitted`, `DECLARE` `in-review`, `REGISTER` `decided`, `REJECT` `information-requested` with a re-read, `MARK_AS_DUPLICATE` `closed` for `duplicate` as an act of staff, `ARCHIVE` no state with a referral to staff since `UNARCHIVE` can undo it, `UNARCHIVE` no move with a re-read; the pin has no `VALIDATE`; seal under LOG-010; `en` and `fr` columns for every surfaced key (INT-076).

## Benefits

- Follow the pinned DCI and G2P Connect registry files for search, subscribe and notify; the G2P Connect files for disburse and mapper; declare the file and commit; a registry reader and a disburser are two declarations, each with its pin, and should sign with separate keys (INT-080).
- Declare the signature profile (Ed25519 envelope, RSA envelope or detached JWS); publish `/.well-known/jwks.json`; JWE optional; never accept an unverifiable message (INT-081).
- Treat `on-search`, `on-subscribe`, `on-status`, `on-disburse` and `notify` as hints: verify as the declared profile defines (envelope over header and message, or detached JWS over the payload), then read `/registry/txn/status`, `/disburse/txn/status` or the record; keep `rcvd`, `pdng`, `succ`, `rjct` beside the read; move nothing by itself (INT-082).
- An acknowledgment never moves a FEE status; only the disbursement status of the `/disburse/txn/status` or `/disburse/sync/txn/status` read may map onto FEE-042, by the table: `rcvd`, `pdng` and `succ` to `submitted` with a re-read, `rjct` to `failed`; never `success`, never a finished status, never a FEE status replaced by `succ`; a registry search sets no payment status (INT-083).
- OpenSPP: monthly tag, API v2 at `/api/v2/spp` with `X-API-Version: 2.0.0`, OAuth client credentials with `resource:action` scopes, external identifiers only, poll or DCI subscribe; should serve DCI when the FPSOT service is a registry (INT-084).
- OpenG2P: target the G2P Connect and DCI interfaces, never a product pin; detached JWS; tested-against releases as footnotes (INT-085).
- openIMIS: release of the pin with `api_fhir_r4` 1.11.2 and `social_protection` 1.6.3; FHIR R4 for insurance, GraphQL for social protection; push through `Subscription` or GraphQL subscription, or poll, then re-read; the 2022 guide is informative; keep sealed copies (INT-086).

## Open data

- Declare `dcat-feed`, `ckan-push` or both (INT-090).
- Feed at `/open-data/catalog.ttl` and `.jsonld` as DCAT-AP 3, Hydra paging, `modified_since`, valid against `dcat-ap-SHACL.ttl`; declared exports only (INT-091).
- One `dcat:Dataset` per export declaration with one distribution per format; license as IRI; frequency as an EU frequency URI through `refresh-frequencies`; `asOf` as `dct:modified`; last filing as `dcat:version` or `dct:issued`; grain and generalization in the description; `dct:conformsTo` the declaring rule (INT-092).
- Snapshot series as `dcat:DatasetSeries`; SKOS schemes as datasets with `dcat:version` from `owl:versionInfo`; decision rule releases one dataset per decision type (INT-093).
- No natural person under PRM-102 and SRQ-080; only the `public` fields of REG-070 through a search mode of REG-080 and REG-083; no REG-084 extract; contact point, author and maintainer are declared role names of the body (INT-094).
- Push: `scheming_dataset_schema_show` and `package_show` first, `package_create` once, then `package_patch` and `resource_patch`; never `package_update` or `resource_update`; token of a dedicated portal user that is an editor of the body and never a sysadmin; conformant when `package_create` succeeds with no manual edit (INT-095).
- Follow the portal profile of `portals.yaml`; frequency code from the crosswalk with the URI beside it, in an extra where the schema accepts one and in the description otherwise; never guess an empty code; never claim `ckan-push` for `open-canada` in this release (INT-096).
- Fluent portals get English and French; single-language portals get the language field; the feed tags every literal (INT-097).

## Consultations

- Decidim at `/api`; machine writes with `/api/sign_in` credentials in a secret store; participant reads with OAuth PKCE `api:read`, never the machine credentials; stay under the rate limit (INT-100).
- A consultation maps onto an admin-created process with a proposals component; hold an idempotency key per posted proposal, store the returned id and search the component for it before any resend; never create a space, a process or a component (INT-101).
- Read back counts and published text only, from fields the declaration lists; never an author name, nickname, email or avatar; the nightly export under the same rule (INT-102).
- Record process, component and proposal ids on the DEC or CAS record; keep a copy of counts and results; a French and an English locale present, such as `fr-CA` and `en`; Consul Democracy read only, hand-off out of band (INT-103).
