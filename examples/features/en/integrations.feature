# language: en
# SPDX-License-Identifier: Community-Spec-1.0
# Scenarios of the FPSOT integrations specification, on the synthetic files of examples/. One
# scenario per convention and one per target page. Each scenario states its identifiers and its
# instants, and the French version holds the same steps with the same quoted values (TST-032).
Feature: Connect an FPSOT service to an outside product without letting the product become the record

  @INT-010
  Scenario: The FPSOT service stays the system of record for a notification that a provider sent
    Given the notification "019b1000-0000-7000-8000-000000000101" recorded on the application file "019b1000-0000-7000-8000-000000000102"
    When the provider purges its copy of the message after "P7D"
    Then the record of the notification still shows the channel "email", the instant "2026-12-10T15:02:00Z" and the delivery status "delivered"

  @INT-011
  Scenario: Every target is pinned by tag, full commit and date read
    Given the pin "jsonforms" of the target "json-forms"
    When the adapter "jsonforms-front-end" claims the page
    Then the pin names the tag "v3.9.0", the commit "8a80d0599f3351655a1fd52efad649e09f5e8b82" and the date read "2026-12-12"

  @INT-012
  Scenario: A callback is a hint until the object is read again
    Given the callback "019b1000-0000-7000-8000-000000000104" for the message "test-notif-9f2a7c1e" verified by its bearer token
    When the adapter reads the message again at "2026-12-10T15:02:42Z"
    Then the callback changed no state and the re-read sets the product status "delivered"

  @INT-013
  Scenario: The adapter owns idempotency
    Given the message sent with the reference "file-7K2M9QPX4-action-needed-1" and the provider id "test-notif-9f2a7c1e"
    When the adapter times out and checks the reference before any resend
    Then it finds the message and sends nothing again

  @INT-014
  Scenario: One credential serves one direction and one target
    Given the notifier client "secret-store://opencrvs/notifier-client" and the confirming client "secret-store://opencrvs/confirm-client"
    When the notifier sends the notification of the event "test-evt-4d2c"
    Then it uses the scope "record.notify[event=birth]" and never the scope "record.action.accept[event=birth]"

  @INT-015
  Scenario: Nothing leaves in a personalisation but a reference, a date and a full link of the body
    Given the send "019b1000-0000-7000-8000-000000000103" with the keys "reference", "deadline" and "link"
    When the adapter builds the personalisation
    Then the link points to "demandes.ville-exemple.example" and no answer, file or other URL travels

  @INT-016
  Scenario: A product status is mapped onto the FPSOT value and kept beside it
    Given the status read "019b1000-0000-7000-8000-000000000107" with the product status "delivered"
    When the adapter applies the mapping "notify-delivery"
    Then the mapped status is "delivered" and the product status stays stored beside it

  @INT-017
  Scenario: Every label that the adapter owns exists in English and in French
    Given the form "https://demandes.ville-exemple.example/forms/permis-chien" version "3"
    When the renderer takes its labels from the message catalog
    Then the question "dogName" has the label "Name of the dog" and the label "Nom du chien"

  @INT-018
  Scenario: Eligibility and residency live in the jurisdiction data
    Given the jurisdiction file "ca/qc.yaml"
    When a Québec body reads who may use a federally hosted notification service
    Then the answer is a row of the jurisdiction data and no rule of a page

  @INT-019
  Scenario: The contract is the API, not the hosted service
    Given the adapter "notify-gc" built against the pin "gc-notify"
    When the body deploys a self-hosted copy of the product at the same API
    Then the adapter claims the same page with the same rules

  @INT-022
  Scenario: A Notify adapter maps the status set of the provider onto the delivery status of the applications specification
    Given the mapping "notify-delivery" with the product statuses "permanent-failure", "temporary-failure" and "sent"
    When the adapter reads each status
    Then "permanent-failure" maps onto "failed", "temporary-failure" onto "pending" with a later re-read, and "sent" onto "sent"

  @INT-030
  Scenario: A renderer injects the 2020-12 validator for an FPSOT form
    Given the renderer configuration "permis-chien-render" for a schema of dialect "https://json-schema.org/draft/2020-12/schema"
    When the front end builds its validator
    Then it injects the class "Ajv2020" with strict "false" and ajv-formats, and lists "unevaluatedProperties" as validated, not rendered

  @INT-043
  Scenario: A GC Forms submission is confirmed within the window of the product
    Given the submission "02-12-a7f3" received by the product at "2026-12-02T18:21:05Z"
    When the adapter reads it at "2026-12-09T13:05:10Z" and confirms it at "2026-12-09T13:05:30Z"
    Then the confirmation falls within "P45D" and the digest of the sealed answers uses "SHA-256"

  @INT-053
  Scenario: A Démarche Numérique webhook is verified over its raw body and followed by a re-read of the dossier
    Given the webhook "019b1000-0000-7000-8000-000000000402" for the dossier "dossier-88213" signed over its raw body "3" seconds after its timestamp
    When the adapter reads the dossier at "2026-12-08T10:15:04Z"
    Then the state "en_instruction" maps onto "in-review" and a webhook "940" seconds old is rejected

  @INT-052
  Scenario: A dossier classé sans suite closes the application file with the reason and the basis of the code of the body
    Given the dossier "dossier-88213" that the instructor classes "sans_suite" with the label "sans-suite-abandon", which the table of the body codes "abandoned"
    When the adapter reads the dossier
    Then the file state is "closed" with the closure reason "abandoned" and the basis of that code, and "sans_suite" stays beside it

  @INT-061
  Scenario: An ODK transform declares what does not cross
    Given the form "inspection-chantier" version "2026.11.20" with "9" fields
    When the adapter maps "6" of them to the schema
    Then it names "calculate: stage_label" and "relevant: photo" among the unsupported elements

  @INT-073
  Scenario: An OpenCRVS trigger is forwarded by ids and confirmed by a dedicated client
    Given the trigger "019b1000-0000-7000-8000-000000000604" for the event "test-evt-4d2c" with the action "REGISTER"
    When the receiver reads the event again at "2026-12-06T09:30:01Z"
    Then it forwards "eventId", "actionId", "type" and "trackingId" only, and accepts the action with the scope "record.action.accept[event=birth]"

  @INT-081
  Scenario: A benefits adapter declares its signature profile and maps the disbursement status onto the fees specification
    Given the adapter "benefits-dci" with the signature profile "ed25519-envelope" and the keys at "https://prestations.exemple.example/.well-known/jwks.json"
    When it reads the disbursement "test-disb-7a20" at "2026-12-03T11:30:00Z"
    Then the product status "pdng" maps onto "submitted" and never replaces it

  @INT-092
  Scenario: A permits export becomes a DCAT-AP 3 dataset with a frequency authority URI
    Given the export "permits-public-export" refreshed "daily" as of "2026-12-11T05:00:00Z"
    When the feed describes it
    Then the dataset carries "http://publications.europa.eu/resource/authority/frequency/DAILY", the license "http://creativecommons.org/licenses/by/4.0/", "2" distributions and no natural person

  @INT-095
  Scenario: A push to a portal reads the dataset first and patches only what the adapter owns
    Given the dataset "vexemple-permis-construction" on the portal "donnees-quebec"
    When the adapter publishes the refresh of "2026-12-11"
    Then it calls "package_show" then "package_patch" and never "package_update", with the portal code "daily" beside the URI

  @INT-102
  Scenario: A consultation adapter reads back counts and published text only
    Given the process "process-77" with the proposals "proposal-5121" and "proposal-5130"
    When the adapter reads the contributions at "2026-12-12T06:00:00Z"
    Then it records "2" proposals, "37" comments and "214" supports on the decision record "019b1000-0000-7000-8000-000000000902" and no author
