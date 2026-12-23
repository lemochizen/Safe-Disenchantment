# Safe Disenchantment (SDE)

Addon pour **WoW Forever** qui repère, à l'hôtel des ventes, les armes et armures vendues en **achat immédiat**
dont le désenchantement rapporte plus que le prix d'achat, et permet de les acheter en un double-clic.

- Scan de l'HDV à l'ouverture : prix des 24 composants d'enchantement, puis armes et armures vertes, bleues et épiques.
- Pour chaque offre : prix, gain moyen, rendement, pire cas et risque de revendre à perte.
- Achat immédiat uniquement, jamais d'enchère.
- Bilan des achats : ce que chaque objet a réellement donné au désenchantement.
- Fonctionne seul ; utilise les données d'**AHPrice** s'il est installé.

## Installation

1. Télécharger l'addon : bouton vert **Code → Download ZIP** en haut de cette page
   (ou, s'il y en a une, la dernière version dans **Releases**, à droite).
2. Décompresser l'archive. Elle contient un dossier `Safe-Disenchantment-main` : ouvrez-le et copiez le dossier
   **`sde`** qu'il contient (celui où se trouve `sde.toc`) dans `World of Warcraft/_forever_/Interface/AddOns/`.
   Le dossier de l'addon doit s'appeler exactement `sde`, sinon le jeu ne le charge pas.
3. Lancer le jeu (ou `/reload`) et vérifier que **Safe Disenchantment** est coché dans la liste des addons.

Mise à jour : remplacer le dossier `sde` par le nouveau. Les réglages et le bilan sont conservés.

## Utilisation

Ouvrez l'hôtel des ventes : la fenêtre SDE s'ouvre à droite et le scan démarre.

| Action | Effet |
|---|---|
| **Double-clic** sur une ligne | achat immédiat de l'annonce vérifiée, sans confirmation |
| **Clic**, puis **Acheter** | relit l'annonce, puis achat avec confirmation (« Racheter » enchaîne au même prix) |
| **Scan complet** | relit les composants et tout l'HDV |
| **Revérifier** | relit seulement les offres affichées (retire celles déjà vendues) |
| **Gain minimum** | gain net moyen sous lequel une offre est masquée (or / argent / cuivre) |
| **Qualités** | Vert / Bleu / Épique : décocher accélère le scan |
| Titre de colonne | trier |
| Bouton **(i)** | aide : colonnes, clics, commandes |

Commandes : `/sde` (ouvrir et scanner), `/sde profit 2g` (gain minimum), `/sde bilan` (achats et résultats ;
`/sde bilan reset` pour effacer), `/sde debug` (diagnostic copiable), `/sde ahprice` (ce qu'AHPrice expose),
`/sde minimap` (masquer ou réafficher le bouton de la minicarte), `/sde tooltip` (masquer ou réafficher la ligne
de l'infobulle).

Mode Auto : la case « Auto » relance un scan 10 s après la fin du précédent tant que l'HDV est ouvert, et alerte (son,
icône qui clignote, ligne dans le chat) à chaque nouvelle offre. Les achats restent manuels. `/sde auto 3` règle le
délai entre deux scans (2 à 60 s).

Infobulle des objets : pour chaque arme ou armure désenchantable, une ligne indique s'il vaut mieux la désenchanter
(icône de désenchantement, valeur nette des composants) ou la vendre au PNJ (icône de pièce). Le désenchantement n'est
conseillé que s'il rapporte au moins 10 % de plus que le PNJ.

Bouton de la minicarte : un clic ouvre le bilan et le debug (deux onglets, texte copiable) ; clic maintenu pour le
déplacer le long du bord de la minicarte.

### Colonnes

- **Prix** : prix d'achat immédiat.
- **Gain** : gain moyen après les 5 % de frais de l'HDV sur la revente des composants.
- **%** : gain ÷ prix d'achat.
- **Pire cas** : gain (ou perte) si le désenchantement donne le moins possible.
- **Risque** : probabilité de revendre les composants moins cher que le prix payé.
- `~` devant un objet : un composant est rare à l'HDV, son prix est compté à 60 %.

## Comment la valeur est calculée

1. **Table de désenchantement** par qualité, niveau d'objet et type (arme / armure), recoupée sur plusieurs sources ;
   en cas de désaccord, la valeur la plus basse.
2. **Prix des composants** : prix le plus bas du moment, plafonné à 110 % d'un prix de référence (médiane des visites
   précédentes, ou le True Value d'AHPrice s'il est plus bas), compté à 60 % si moins de 5 unités sont en vente.
3. **Tirages rares** (10 % de chance ou moins, comme le cristal du Nexus des bleus) : jamais comptés au-dessus des
   résultats courants. Un objet n'est jamais « rentable » grâce à un gros lot improbable.
4. **Avec AHPrice** : si les désenchantements réellement observés d'un objet (10 au moins) valent moins que la table,
   ils la remplacent.
5. Une offre s'affiche si le prix est **au plus 95 % de la valeur nette** et si le gain dépasse le gain minimum.
6. Objets non désenchantables (liste issue de Molinari) et objets cosmétiques exclus.

La revente suppose l'HDV de votre faction (5 % de frais ; 15 % dans un HDV neutre).

## Sécurité et limites

- L'achat demande toujours un clic du joueur (règle du jeu) : SDE n'achète jamais seul.
- La confirmation achète exactement l'annonce et le prix affichés.
- Or insuffisant, annonce déjà vendue, HDV occupé : l'achat n'est pas envoyé ou est refusé sans rien dépenser.
- Le gain est calculé au prix actuel des composants : il peut baisser si leur prix baisse avant la revente.
- Non évalués : verts au-delà de l'ilvl 65, bleus au-delà de 86, épiques au-delà de 92.
- Interface en français.

## Compatibilité

- Client : WoW Forever (Interface 16001).
- **AHPrice** (facultatif) : prix de référence (`AHPriceAPI.GetTrueValue`) et désenchantements observés ;
  SDE se met en pause pendant le scan complet d'AHPrice.
- **Molinari** : compatible ; les désenchantements faits avec Molinari apparaissent dans `/sde bilan`.
- **Auctionator, ForeverProfiteer, Disenchantry** : compatibles. Une seule recherche à la fois est possible à l'HDV :
  si une autre recherche est lancée pendant le scan de SDE, SDE s'arrête proprement (« Scan interrompu ») ; cliquez
  sur « Scan complet » pour le relancer. Les autres addons font de même quand SDE relance son scan.
- Données sauvegardées : `SDEDB` (réglages, 12 prix par composant, 40 derniers achats).

## Retours de test

Merci de signaler tout problème ou idée dans l'onglet **Issues** du dépôt (ou directement à l'auteur), avec si possible :

- le texte de `/sde debug` et de `/sde bilan` après une session d'achats (fenêtres copiables : Ctrl+A puis Ctrl+C) ;
- une capture de la fenêtre ;
- le message complet de toute erreur Lua (activer l'affichage avec `/console scriptErrors 1`) ;
- ce qui a paru confus, lent ou faux.

## Licence

MIT, voir `LICENSE`. La liste des objets non désenchantables provient de Molinari (licence MIT) :
voir `sde/THIRD-PARTY-NOTICES.md`.

## Pour les contributeurs

- Tout le code est dans `sde/sde.lua` (Lua 5.1, sans bibliothèque externe). Sections : réglages, tables de désenchantement,
  prix, calcul (`Outcomes`, `Bonus`, `Summarize`), pont AHPrice (`AHP`), requêtes HDV (`Expect`, `SendWhenReady`),
  offres et vérification, achat, bilan, scan, interface, événements.
- Limite Lua de 200 variables locales par fichier : regrouper les nouvelles variables dans une table ou un bloc `do`.
- `PlaceBid` doit rester appelé depuis un clic du joueur.
- Toute modification de la table de désenchantement doit être recoupée sur plusieurs sources, en niveau d'objet.
- Historique : `CHANGELOG.md`.
