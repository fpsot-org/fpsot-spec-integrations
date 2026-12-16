# Terms needed

Entries in the format of `termbase/terms.yaml` of fpsot-spec-writing, for a pull request to the term base.
The pages of this specification write these terms in plain text for now, and will use the term attributes once the term base has them.
French forms marked "to confirm" have no record that the writer could check in the Grand dictionnaire terminologique (GDT) of the Office québécois de la langue française or in TERMIUM Plus.
French forms that come from a text that the research read say so in their source.
The term base already holds *provider adapter* (« adaptateur de fournisseur »), *provider notification* (« avis du fournisseur »), *form definition* (« définition de formulaire ») and *conformance class*, which these pages reuse.

## Decisions for the lead (provisional French forms)

1. **integration note → « note d’intégration »**, one page of this specification about one target: an adapter contract, a mapping and conformance remarks (INT-001). To confirm.
2. **adapter → « adaptateur »**. The term base has *provider adapter* « adaptateur de fournisseur » for the fees specification. This specification uses the bare term for an adapter of any target and says so in INT-001; the fees term stays the payment case of it. To confirm.
3. **integration target → « cible d’intégration »**, the outside product or interface that a page covers (INT-002). The pages shorten it to « cible » once the full form appeared. To confirm.
4. **pin → « épingle »**, the record of product, tag, full commit, date read and license that binds a page (INT-011). The GDT gives *épingler* for the software sense of *pin*. The pages write « version épinglée » for the section title and « épingle » for the record. The lead may prefer « version épinglée » throughout; **decision for the lead**.
5. **callback → « appel de retour (webhook) »**, the HTTP message that a product sends to the adapter (INT-012). « Rappel » was set aside because the notify page uses it for the reminders of APP-084 (« rappel d’échéance »), and one French word for two notions would collide inside one page. The GDT returned no record for the HTTP sense on 2026-12-13; « appel de retour » follows the usual rendering of *callback* in programming. The term base translates the fees term *provider notification* as « avis du fournisseur »; this specification needs the generic word for the mechanism, and keeps « webhook » in parentheses at the first use of a page. The FR label of the scheme `callback-verifications` is « Vérifications des appels de retour ». To confirm.
6. **personalisation → « personnalisation »**, the key and value map of a Notify message (INT-023). The English keeps the spelling of the product field `personalisation`, which the US spelling check skips as code. To confirm.
7. **renderer → « moteur de rendu »**, a front-end component that lays out a form and exchanges nothing with a product (INT-030). To confirm.
8. **form owner → « propriétaire du formulaire »**, a product that authors and stores forms and exposes them read-only (INT-040, INT-050, INT-060). To confirm.
9. **read adapter → « adaptateur en lecture »**, an adapter that reads descriptors and submissions and writes nothing to the product (INT-040). To confirm.
10. **system of record → « système de référence »**, the record that a sibling rule requires and that the FPSOT service keeps (INT-010). Québec usage; « système d’enregistrement » set aside. To confirm.
11. **open data → « données ouvertes »**. Sourced in the name and the pages of Données Québec.
12. **dataset → « jeu de données »**. Sourced in the pages of Données Québec.
13. **distribution → « distribution »**, as the French DCAT-AP vocabulary writes `dcat:Distribution`. To confirm.
14. **catalog → « catalogue »**, the DCAT catalog of exports that the feed serves (INT-091). The English pages write *catalog* under the US spelling rule, except in the titles of outside sources. To confirm.
15. **harvesting → « moissonnage »**. Sourced in the guides of data.gouv.fr.
16. **frequency crosswalk → « table de correspondance des fréquences »**, the mapping between the FPSOT refresh value, the EU frequency list and the portal codes (INT-096). To confirm.
17. **participatory process → « processus participatif »**. Sourced in the French locale of Decidim.
18. **proposal → « proposition »**, the item that an adapter posts into a Decidim component (INT-101). To confirm.
19. **civil registration → « état civil »**. Sourced in the name of the Directeur de l’état civil. The page title is « État civil ».
20. **disbursement → « versement »**, a payer-side payment of a benefit (INT-083). To confirm. The mapping table of Démarche Numérique maps `sans_suite` onto `withdrawn` of APP-030, a narrower meaning than the product word, which also covers an inadmissible, abandoned or duplicate dossier; the French review and the owners of the applications specification decide whether APP-030 needs a value for a file closed without a decision on the merits (INT-052).
21. **social registry → « registre social »**, the DCI registry type that OpenSPP serves (INT-084). To confirm.
22. **action trigger → « déclencheur d’action »**, the hook of the OpenCRVS country configuration (INT-072). To confirm.
23. **country configuration → « configuration nationale »**, the repository that an OpenCRVS deployment forks (INT-070). To confirm.
24. **signature profile → « profil de signature »**, the declared way a benefits adapter signs its envelopes (INT-081). To confirm.
25. **lossy transform → « transformation avec perte »**, a transform between a JSON Schema and a form model of a product that drops features (INT-061). To confirm.
26. **status mapping → « table de correspondance des états »** and **machine status → « état machine »** (INT-016, INT-022). To confirm.
27. **trigger receiver → « récepteur de déclencheurs »** and **notifier → « notificateur »**, the two OpenCRVS adapters (INT-071, INT-072). To confirm.
28. **Class names.** The model names its records `AdapterDeclaration`, `TargetPin`, `StatusMapping`, `IntegrationExchange`, `IntegrationLanguageTag` and `IntegrationRuleId`, since the imported applications and fees models define `ProfileDefaults`, `ProfileSource`, `Verification`, `JurisdictionCode` and `MonthDay` differently and the decisions model defines `LanguageTag`. The model never ranges a slot over those names.
29. **Concept scheme dates.** The Turtle sources of the four schemes carry `dct:modified` 2026-12-13 and `dct:publisher` <https://fpsot.org/>; the release should set the date of the tag. `adapter-directions`, `callback-verifications` and `adapter-modes` are closed lists; `refresh-frequencies` is an open seed with mappings onto the EU frequency list (VOC-037, VOC-041).
30. **Conformance class names.** The classes read `adapter for <target>` and `renderer for json-forms` in English in both languages, as code identifiers (INT-002). The lead may prefer a French form for the French pages.
31. **commit → « commit »**, the forty-character identifier of a pin (INT-011). The French pages keep the English word, as the writing and documentation specifications do for Git terms; the GDT entry for the Git sense was not checked. To confirm.
32. **mutual TLS → « TLS mutuel »**, the callback verification in which both ends present a certificate (INT-072); the concept `mutual-tls` of the scheme `callback-verifications`. To confirm.
33. **overlay → « surcouche »**, the file of the body, keyed by element id, descriptor id or field name, that gives the purpose, the profiles and the collection notice that a form owner does not hold (INT-040, INT-051, INT-060). To confirm.
34. **reader → « lecteur »** and **confirmer → « confirmateur »**, the third and fourth OpenCRVS adapters beside the notifier and the trigger receiver (INT-073, INT-074). To confirm.
35. **locale → « paramètres régionaux »**, the language setting of a Decidim instance (INT-103), after the OQLF usage; the French pages no longer write « locale ». To confirm.
36. **closure code → « code de fermeture »**, the code that a body gives a closure in a product, such as a label of a dossier, and that its table maps onto a closure reason and a basis (INT-055); and **referral to staff → « renvoi au personnel »**, a move that the adapter leaves to staff of the body and records (INT-016). To confirm.

```yaml
  - id: integration-note
    kind: term
    en: {full: "integration note", definition: "A page of the integrations specification about one outside target: an adapter contract, a mapping onto the rules of the other specifications and conformance remarks."}
    fr: {full: "note d’intégration", definition: "Page de la spécification sur les intégrations portant sur une cible externe : un contrat d’adaptateur, une correspondance avec les règles des autres spécifications et des remarques de conformité."}
    source: {name: "FPSOT integrations specification, INT-001; French form to confirm, see decision 1", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: adapter
    kind: term
    en: {full: "adapter", definition: "The component that connects an FPSOT service to one outside product or interface, follows a pin and maps the product onto the rules of the FPSOT specifications."}
    fr: {full: "adaptateur", definition: "Composant qui relie un service FPSOT à un produit ou à une interface externe, suit une épingle et met le produit en correspondance avec les règles des spécifications FPSOT."}
    source: {name: "FPSOT integrations specification, INT-001; the fees specification's provider adapter is the payment case; French form to confirm, see decision 2", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: integration-target
    kind: term
    en: {full: "integration target", definition: "An outside product or interface that one page of the integrations specification covers and pins."}
    fr: {full: "cible d’intégration", definition: "Produit ou interface externe qu’une page de la spécification sur les intégrations couvre et épingle."}
    source: {name: "FPSOT integrations specification, INT-002; French form to confirm, see decision 3", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: pin
    kind: term
    en: {full: "pin", definition: "The record of a product, its tag, its full commit, the date read, its license and the endpoints used, which a page quotes and an adapter follows."}
    fr: {full: "épingle", definition: "Enregistrement d’un produit, de son étiquette, de son commit complet, de la date de lecture, de sa licence et des points d’accès employés, que cite une page et que suit un adaptateur."}
    source: {name: "FPSOT integrations specification, INT-011; after the GDT entry épingler for the software sense of pin; decision 4 for the lead", url: "https://vitrinelinguistique.oqlf.gouv.qc.ca/", checked: "2026-12-13"}
  - id: callback
    kind: term
    en: {full: "callback", definition: "An HTTP message that a product sends to an adapter to signal a change, often called a webhook; a hint that the adapter verifies and follows with a read of the object."}
    fr: {full: "appel de retour", definition: "Message HTTP qu’un produit envoie à un adaptateur pour signaler un changement, souvent appelé webhook; indice que l’adaptateur vérifie et fait suivre d’une relecture de l’objet."}
    source: {name: "FPSOT integrations specification, INT-012; the fees specification's provider notification is the signed payment case; French form to confirm, see decision 5", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: renderer
    kind: term
    en: {full: "renderer", definition: "A front-end component that lays out and validates a form definition and exchanges nothing with an outside product."}
    fr: {full: "moteur de rendu", definition: "Composant d’interface qui met en page et valide une définition de formulaire et n’échange rien avec un produit externe."}
    source: {name: "FPSOT integrations specification, INT-030; French form to confirm, see decision 7", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: form-owner
    kind: term
    en: {full: "form owner", definition: "A product that authors and stores forms and exposes their definitions and submissions read-only to an adapter."}
    fr: {full: "propriétaire du formulaire", definition: "Produit qui rédige et stocke des formulaires et n’expose leurs définitions et leurs soumissions qu’en lecture à un adaptateur."}
    source: {name: "FPSOT integrations specification, INT-040, INT-050, INT-060; French form to confirm, see decision 8", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: read-adapter
    kind: term
    en: {full: "read adapter", definition: "An adapter that reads form descriptors and submissions at a product into form definitions and sealed answers, and writes nothing to the product."}
    fr: {full: "adaptateur en lecture", definition: "Adaptateur qui lit les descripteurs de formulaire et les soumissions chez un produit en définitions de formulaire et en réponses scellées, et n’écrit rien dans le produit."}
    source: {name: "FPSOT integrations specification, INT-040; French form to confirm, see decision 9", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: system-of-record
    kind: term
    en: {full: "system of record", definition: "The FPSOT service that keeps the record a sibling rule requires, such as the notification record or the sealed answers, which no outside product holds alone."}
    fr: {full: "système de référence", definition: "Service FPSOT qui garde l’enregistrement qu’une règle sœur exige, comme l’enregistrement de notification ou les réponses scellées, qu’aucun produit externe ne détient seul."}
    source: {name: "FPSOT integrations specification, INT-010; Québec usage; French form to confirm, see decision 10", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: open-data
    kind: term
    en: {full: "open data", definition: "Data that a body publishes under an open license for anyone to reuse, as a declared export of an FPSOT specification."}
    fr: {full: "données ouvertes", definition: "Données qu’un organisme publie sous une licence ouverte pour que quiconque les réutilise, comme exportation déclarée d’une spécification FPSOT."}
    source: {name: "Données Québec, lignes directrices sur la diffusion de données ouvertes; FPSOT integrations specification, INT-090", url: "https://www.donneesquebec.ca/lignes-directrices-sur-la-diffusion-de-donnees-ouvertes/", checked: "2026-12-12"}
  - id: dataset
    kind: term
    en: {full: "dataset", definition: "A dcat:Dataset that describes one declared export, with one distribution per format."}
    fr: {full: "jeu de données", definition: "dcat:Dataset qui décrit une exportation déclarée, avec une distribution par format."}
    source: {name: "Données Québec, créer un jeu de données; FPSOT integrations specification, INT-092", url: "https://www.donneesquebec.ca/creer-un-jeu-de-donnees/", checked: "2026-12-12"}
  - id: harvesting
    kind: term
    en: {full: "harvesting", definition: "The reading of a DCAT catalog by another portal that copies its datasets, with Hydra paging and a modified_since filter."}
    fr: {full: "moissonnage", definition: "Lecture d’un catalogue DCAT par un autre portail qui en copie les jeux de données, avec la pagination Hydra et un filtre modified_since."}
    source: {name: "Guides de data.gouv.fr, comprendre le moissonnage; FPSOT integrations specification, INT-091", url: "https://guides.data.gouv.fr/", checked: "2026-12-12"}
  - id: frequency-crosswalk
    kind: term
    en: {full: "frequency crosswalk", definition: "The mapping between the FPSOT refresh value, the frequency authority list of the European Union and the frequency codes of each portal."}
    fr: {full: "table de correspondance des fréquences", definition: "Correspondance entre la valeur de rafraîchissement FPSOT, la liste d’autorité des fréquences de l’Union européenne et les codes de fréquence de chaque portail."}
    source: {name: "FPSOT integrations specification, INT-096; French form to confirm, see decision 16", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: participatory-process
    kind: term
    en: {full: "participatory process", definition: "A Decidim space that an administrator creates, with its dates, phases and components, into which an adapter posts proposals."}
    fr: {full: "processus participatif", definition: "Espace Decidim qu’un administrateur crée, avec ses dates, ses phases et ses composants, dans lequel un adaptateur publie des propositions."}
    source: {name: "Decidim, locale fr-CA of decidim-core; FPSOT integrations specification, INT-101", url: "https://github.com/decidim/decidim/tree/v0.32.3/decidim-core/config/locales", checked: "2026-12-12"}
  - id: civil-registration
    kind: term
    en: {full: "civil registration", definition: "The recording of births, deaths and other vital events by a registrar, which an adapter notifies, receives triggers from or reads."}
    fr: {full: "état civil", definition: "Enregistrement des naissances, des décès et des autres faits d’état civil par un registraire, qu’un adaptateur notifie, dont il reçoit des déclencheurs ou qu’il lit."}
    source: {name: "Directeur de l’état civil du Québec; FPSOT integrations specification, INT-070", url: "https://www.quebec.ca/famille-et-soutien-aux-personnes/grossesse-parentalite/demarches-nouveaux-parents/declarer-naissance", checked: "2026-12-12"}
  - id: disbursement
    kind: term
    en: {full: "disbursement", definition: "A payer-side payment of a benefit to a person, whose status an adapter maps onto the payment status of the fees specification."}
    fr: {full: "versement", definition: "Paiement d’une prestation à une personne du côté payeur, dont l’état est mis en correspondance par un adaptateur avec l’état de paiement de la spécification sur les frais."}
    source: {name: "FPSOT integrations specification, INT-083; French form to confirm, see decision 20", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: social-registry
    kind: term
    en: {full: "social registry", definition: "A registry of persons and households for social programs, served or read through the DCI registry interface."}
    fr: {full: "registre social", definition: "Registre des personnes et des ménages pour les programmes sociaux, servi ou lu par l’interface de registre DCI."}
    source: {name: "FPSOT integrations specification, INT-084; French form to confirm, see decision 21", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: action-trigger
    kind: term
    en: {full: "action trigger", definition: "A hook of the OpenCRVS country configuration that receives the record document of an action and may pause the workflow until a dedicated client accepts or rejects."}
    fr: {full: "déclencheur d’action", definition: "Crochet de la configuration nationale d’OpenCRVS qui reçoit le document d’enregistrement d’une action et peut suspendre le flux jusqu’à ce qu’un client dédié accepte ou rejette."}
    source: {name: "FPSOT integrations specification, INT-072; French form to confirm, see decision 22", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: country-configuration
    kind: term
    en: {full: "country configuration", definition: "The repository that an OpenCRVS deployment forks, which holds its event types, declaration field ids, scopes, triggers and language columns."}
    fr: {full: "configuration nationale", definition: "Dépôt qu’un déploiement OpenCRVS dérive, qui tient ses types d’événement, ses identifiants de champ de déclaration, ses portées, ses déclencheurs et ses colonnes de langue."}
    source: {name: "FPSOT integrations specification, INT-070; French form to confirm, see decision 23", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: signature-profile
    kind: term
    en: {full: "signature profile", definition: "The declared way a benefits adapter signs its messages: an Ed25519 envelope signature, an RSA envelope signature or a detached JWS, with published keys."}
    fr: {full: "profil de signature", definition: "Façon déclarée dont un adaptateur de prestations signe ses messages : signature d’enveloppe Ed25519, signature d’enveloppe RSA ou JWS détaché, avec des clés publiées."}
    source: {name: "FPSOT integrations specification, INT-081; French form to confirm, see decision 24", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
  - id: lossy-transform
    kind: term
    en: {full: "lossy transform", definition: "A transform between a JSON Schema and the form model of a product that drops features, which the adapter declares with the list of what does not cross."}
    fr: {full: "transformation avec perte", definition: "Transformation entre un schéma JSON et le modèle de formulaire d’un produit qui abandonne des fonctions, que l’adaptateur déclare avec la liste de ce qui ne passe pas."}
    source: {name: "FPSOT integrations specification, INT-061; French form to confirm, see decision 25", url: "https://github.com/fpsot-org/fpsot-spec-integrations", checked: "2026-12-13"}
```
