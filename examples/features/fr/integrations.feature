# language: fr
# SPDX-License-Identifier: Community-Spec-1.0
# Scénarios de la spécification FPSOT sur les intégrations, sur les fichiers synthétiques de
# examples/. Un scénario par convention et un par page cible. Chaque scénario donne ses
# identifiants et ses instants, et la version anglaise tient les mêmes étapes avec les mêmes
# valeurs citées (TST-032).
Fonctionnalité: Relier un service FPSOT à un produit externe sans laisser le produit devenir l’enregistrement

  @INT-010
  Scénario: Le service FPSOT reste le système de référence d’une notification envoyée par un fournisseur
    Soit la notification "019b1000-0000-7000-8000-000000000101" consignée au dossier de demande "019b1000-0000-7000-8000-000000000102"
    Quand le fournisseur purge sa copie du message après "P7D"
    Alors l’enregistrement de la notification montre encore le canal "email", l’instant "2026-12-10T15:02:00Z" et l’état de livraison "delivered"

  @INT-011
  Scénario: Chaque cible est épinglée par étiquette, commit complet et date de lecture
    Soit l’épingle "jsonforms" de la cible "json-forms"
    Quand l’adaptateur "jsonforms-front-end" revendique la page
    Alors l’épingle nomme l’étiquette "v3.9.0", le commit "8a80d0599f3351655a1fd52efad649e09f5e8b82" et la date de lecture "2026-12-12"

  @INT-012
  Scénario: Un appel de retour est un indice jusqu’à la relecture de l’objet
    Soit l’appel de retour "019b1000-0000-7000-8000-000000000104" du message "test-notif-9f2a7c1e" vérifié par son jeton porteur
    Quand l’adaptateur relit le message à "2026-12-10T15:02:42Z"
    Alors l’appel de retour n’a changé aucun état et la relecture fixe l’état du produit "delivered"

  @INT-013
  Scénario: L’adaptateur est responsable de l’idempotence
    Soit le message envoyé avec la référence "file-7K2M9QPX4-action-needed-1" et l’identifiant du fournisseur "test-notif-9f2a7c1e"
    Quand l’adaptateur subit un délai dépassé et vérifie la référence avant tout renvoi
    Alors il trouve le message et ne renvoie rien

  @INT-014
  Scénario: Un justificatif sert une direction et une cible
    Soit le client notificateur "secret-store://opencrvs/notifier-client" et le client confirmateur "secret-store://opencrvs/confirm-client"
    Quand le notificateur envoie la notification de l’événement "test-evt-4d2c"
    Alors il emploie la portée "record.notify[event=birth]" et jamais la portée "record.action.accept[event=birth]"

  @INT-015
  Scénario: Rien ne sort dans une personnalisation sauf une référence, une date et un lien complet de l’organisme
    Soit l’envoi "019b1000-0000-7000-8000-000000000103" avec les clés "reference", "deadline" et "link"
    Quand l’adaptateur construit la personnalisation
    Alors le lien pointe vers "demandes.ville-exemple.example" et aucune réponse, aucun fichier ni aucune autre URL ne voyage

  @INT-016
  Scénario: Un état du produit est mis en correspondance avec la valeur FPSOT et gardé à côté
    Soit la lecture d’état "019b1000-0000-7000-8000-000000000107" avec l’état du produit "delivered"
    Quand l’adaptateur applique la table "notify-delivery"
    Alors l’état mis en correspondance est "delivered" et l’état du produit reste stocké à côté

  @INT-017
  Scénario: Chaque libellé que possède l’adaptateur existe en anglais et en français
    Soit le formulaire "https://demandes.ville-exemple.example/forms/permis-chien" version "3"
    Quand le moteur de rendu prend ses libellés dans le catalogue de messages
    Alors la question "dogName" a le libellé "Name of the dog" et le libellé "Nom du chien"

  @INT-018
  Scénario: L’admissibilité et la résidence vivent dans les données juridictionnelles
    Soit le fichier juridictionnel "ca/qc.yaml"
    Quand un organisme québécois lit qui peut utiliser un service de notification hébergé par le gouvernement fédéral
    Alors la réponse est une ligne des données juridictionnelles et aucune règle d’une page

  @INT-019
  Scénario: Le contrat est l’API, non le service hébergé
    Soit l’adaptateur "notify-gc" construit sur l’épingle "gc-notify"
    Quand l’organisme déploie une copie autohébergée du produit à la même API
    Alors l’adaptateur revendique la même page avec les mêmes règles

  @INT-022
  Scénario: Un adaptateur Notify met l’ensemble d’états du fournisseur en correspondance avec l’état de livraison de la spécification sur les demandes
    Soit la table "notify-delivery" avec les états du produit "permanent-failure", "temporary-failure" et "sent"
    Quand l’adaptateur lit chaque état
    Alors "permanent-failure" devient "failed", "temporary-failure" devient "pending" avec une relecture ultérieure, et "sent" devient "sent"

  @INT-030
  Scénario: Un moteur de rendu injecte le validateur 2020-12 pour un formulaire FPSOT
    Soit la configuration de rendu "permis-chien-render" pour un schéma du dialecte "https://json-schema.org/draft/2020-12/schema"
    Quand l’interface construit son validateur
    Alors elle injecte la classe "Ajv2020" avec strict "false" et ajv-formats, et liste "unevaluatedProperties" comme validé, non rendu

  @INT-043
  Scénario: Une soumission GC Forms est confirmée dans la fenêtre du produit
    Soit la soumission "02-12-a7f3" reçue par le produit à "2026-12-02T18:21:05Z"
    Quand l’adaptateur la lit à "2026-12-09T13:05:10Z" et la confirme à "2026-12-09T13:05:30Z"
    Alors la confirmation tombe dans "P45D" et l’empreinte des réponses scellées emploie "SHA-256"

  @INT-053
  Scénario: Un appel de retour de Démarche Numérique est vérifié sur son corps brut et suivi d’une relecture du dossier
    Soit l’appel de retour "019b1000-0000-7000-8000-000000000402" du dossier "dossier-88213" signé sur son corps brut "3" secondes après son horodatage
    Quand l’adaptateur relit le dossier à "2026-12-08T10:15:04Z"
    Alors l’état "en_instruction" devient "in-review" et un appel de retour vieux de "940" secondes est rejeté

  @INT-052
  Scénario: Un dossier classé sans suite ferme le dossier de demande avec le motif et le fondement du code de l’organisme
    Soit le dossier "dossier-88213" que l’instructeur classe "sans_suite" avec l’étiquette "sans-suite-abandon", que la table de l’organisme code "abandoned"
    Quand l’adaptateur relit le dossier
    Alors l’état du dossier de demande est "closed" avec le motif de fermeture "abandoned" et le fondement de ce code, et "sans_suite" reste à côté

  @INT-061
  Scénario: Une transformation ODK déclare ce qui ne passe pas
    Soit le formulaire "inspection-chantier" version "2026.11.20" avec "9" champs
    Quand l’adaptateur en met "6" en correspondance avec le schéma
    Alors il nomme "calculate: stage_label" et "relevant: photo" parmi les éléments non pris en charge

  @INT-073
  Scénario: Un déclencheur OpenCRVS est transmis par identifiants et confirmé par un client dédié
    Soit le déclencheur "019b1000-0000-7000-8000-000000000604" de l’événement "test-evt-4d2c" avec l’action "REGISTER"
    Quand le récepteur relit l’événement à "2026-12-06T09:30:01Z"
    Alors il transmet seulement "eventId", "actionId", "type" et "trackingId", et accepte l’action avec la portée "record.action.accept[event=birth]"

  @INT-081
  Scénario: Un adaptateur de prestations déclare son profil de signature et met l’état du versement en correspondance avec la spécification sur les frais
    Soit l’adaptateur "benefits-dci" avec le profil de signature "ed25519-envelope" et les clés à "https://prestations.exemple.example/.well-known/jwks.json"
    Quand il lit le versement "test-disb-7a20" à "2026-12-03T11:30:00Z"
    Alors l’état du produit "pdng" devient "submitted" et ne le remplace jamais

  @INT-092
  Scénario: Une exportation de permis devient un jeu de données DCAT-AP 3 avec un URI d’autorité de fréquence
    Soit l’exportation "permits-public-export" rafraîchie "daily" en date du "2026-12-11T05:00:00Z"
    Quand le flux la décrit
    Alors le jeu de données porte "http://publications.europa.eu/resource/authority/frequency/DAILY", la licence "http://creativecommons.org/licenses/by/4.0/", "2" distributions et aucune personne physique

  @INT-095
  Scénario: Une poussée vers un portail lit d’abord le jeu de données et ne corrige que ce que l’adaptateur possède
    Soit le jeu de données "vexemple-permis-construction" sur le portail "donnees-quebec"
    Quand l’adaptateur publie le rafraîchissement du "2026-12-11"
    Alors il appelle "package_show" puis "package_patch" et jamais "package_update", avec le code de portail "daily" à côté de l’URI

  @INT-102
  Scénario: Un adaptateur de consultation ne relit que des nombres et du texte publié
    Soit le processus "process-77" avec les propositions "proposal-5121" et "proposal-5130"
    Quand l’adaptateur lit les contributions à "2026-12-12T06:00:00Z"
    Alors il consigne "2" propositions, "37" commentaires et "214" appuis sur l’enregistrement de décision "019b1000-0000-7000-8000-000000000902" et aucun auteur
