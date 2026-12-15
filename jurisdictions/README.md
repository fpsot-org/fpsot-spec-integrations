# Jurisdictions

Comparison data per jurisdiction.
The format is defined by the FPSOT documentation specification (fpsot-spec-doc), in `model/jurisdiction.yaml`.

- `baseline.yaml` lists the topics, and one row per compared requirement with its international baseline and FPSOT default.
- `ca.yaml` holds Canada (the federal products GC Notify and GC Forms, the federal open-data instruments and license, the absence of a federal consultation target), `ca/qc.yaml` holds Québec (eligibility of a Québec body, the act on the governance of information resources, Données Québec and Montréal, the government consultation platform), `fr.yaml` holds France (Démarche Numérique and data.gouv.fr, comparison only) and `gb.yaml` holds the United Kingdom (GOV.UK Notify only), under its ISO 3166 code `GB`.

The topics are eligibility (who may use a hosted product), residency (where its data sits), the legal basis of open-data publication, the open-data license, and the consultation platform offered to public bodies.
These are the values that INT-003 and INT-018 keep out of the conventions and the page rules.
The rows are keyed by the rule that sends the adapter to this data: INT-018 for eligibility, INT-003 for residency, INT-092 for the legal basis, INT-096 for the license and INT-100 for the platform offered.
A row whose source answered 403 to automated readers, or a PDF that nobody read, says "To be verified" and rests on its archived copy only.
Ontario has no file: nothing was read beyond a 403.

The continuous integration writes the comparison pages under `docs/modules/<lang>/pages/jurisdictions/`.
Do not edit those pages by hand.
