# Historique des versions

Majeure = change les offres affichées ou le calcul ; mineure = fiabilité, confort, affichage.

## 1.37.1 — 2026-12-23 — mineure
- Mode Auto : délai entre la fin d'un scan et le suivant réglable de 2 à 60 s avec `/sde auto N` (10 s par défaut, mémorisé). Avec seulement les bleus cochés, un scan prend souvent moins de 3 s : `/sde auto 3` montre une nouvelle offre jusqu'à 7 s plus tôt.

## 1.37.0 — 2026-12-20 — mode Auto
- Case « Auto » à côté de « Revérifier » : SDE relance un scan 10 s après la fin du précédent, tant que la case est cochée et l'HDV ouvert (avec seulement les bleus et épiques cochés, environ un scan toutes les 16 à 18 s).
- Alerte pour chaque offre encore jamais vue : son discret, icône de WoW qui clignote dans la barre des tâches, ligne dans le chat (objet, prix, gain). Les offres déjà affichées quand on coche la case ne sonnent pas.
- Pause automatique pendant un choix (15 s après un clic sur une ligne), une confirmation d'achat ou un achat en cours ; arrêt à la fermeture de l'HDV. Les achats restent manuels, le jeu exige un clic.

## 1.36.0 — 2026-12-19 — infobulle désenchanter / vendre au PNJ
- Nouvelle ligne dans l'infobulle des armes et armures désenchantables (sacs, banque, HDV, butin, liens) : icône de désenchantement et « Désenchanter : valeur » quand le désenchantement rapporte au moins 10 % de plus que le PNJ, sinon icône de pièce et « Vendre au PNJ : prix ». Valeur nette (5 % de frais déduits), même table et mêmes prix plafonnés que le scan ; pour les verts, le pire cas est indiqué.
- Prix des composants : ceux du dernier passage à l'HDV de la session ; avant le premier passage (après un /reload), médiane des visites enregistrées, avec la date. Rien n'est calculé hors de l'ouverture d'une infobulle, rien n'est enregistré.
- `/sde tooltip` masque ou réaffiche la ligne.

## 1.35.3 — 2026-12-19 — correctif (bilan)
- Désenchantements enchaînés rapidement : SDE pouvait reprendre l'objet « verrouillé » du désenchantement précédent et attribuer le butin d'un objet à un autre (cas réel : 2 Lesser Astral Essence d'un objet vert comptées pour une Magister's Belt bleue, bilan affiché à −32 %). Seul un verrou tout récent (1,5 s) est pris, et il ne sert qu'une fois.
- Contrôle de cohérence : un résultat n'est rattaché à un achat que si les composants reçus sont possibles pour cet objet (table de désenchantement ; tolérance aux tranches voisines de même qualité). Sinon : « non rattaché », avec la raison dans `/sde debug`.
- Au chargement, les résultats déjà enregistrés et impossibles pour leur objet sont retirés du bilan (l'achat redevient « pas encore désenchanté »).
- `/sde debug` : la durée affichée reste celle du scan après un « Revérifier ».

## 1.35.2 — 2026-12-18 — correctif
- Mémoire : la liste de dédoublonnage des tranches (≈ 28 000 clés) est libérée dès la fin du scan au lieu d'attendre le scan suivant (41 Mo constatés en jeu au lieu de ≈ 27).

## 1.35.1 — 2026-12-18 — correctif
- L'HDV ramène tout niveau au-delà de 60 à 60 : la tranche « 61+ » renvoyait les mêmes objets que la tranche 60, et SDE la prenait pour un filtre ignoré (armures vertes déjà lues effacées, 4 447 lots au lieu de ≈ 29 000). Dernières tranches maintenant ouvertes (60+ pour les armures, 56+ pour les armes).
- La détection d'un filtre ignoré est remplacée par un dédoublonnage : un lot déjà lu dans une autre tranche est écarté, rien n'est jamais compté deux fois et rien n'est jamais effacé. Trois tranches de suite entièrement en double = filtre ignoré, recherche unique aux scans suivants. Réglage enregistré à tort par la 1.35.0 effacé. Nouvelle ligne « tranches de niveau » dans `/sde debug`.

## 1.35.0 — 2026-12-18 — majeure
- Correctif de la 1.34.0 : sur Forever, le filtre de niveau de l'HDV porte sur le niveau de l'objet, pas sur le niveau requis. La 1.34.0 croyait alors à tort que le filtre était ignoré (tranche « 61+ »), effaçait les armures vertes déjà lues et repassait en recherche unique, avec les gels. Le filtre n'est maintenant jugé ignoré que si une tranche renvoie la même première page qu'une autre, ou si ses objets sortent de la tranche à la fois par leur niveau et par leur niveau requis. Le repli enregistré à tort par la 1.34.0 est effacé.
- Tranches plus fines : une par niveau pour les armures vertes, de 5 niveaux pour les armes vertes. Chaque recherche fait environ une page : un addon qui relit toute la liste à chaque page (AHPrice) ne traite plus qu'environ 500 lignes à la fois.
- Les tranches qui ont donné des offres aux derniers passages sont lues en premier (juste après les épiques et les bleues) : les affaires habituelles s'affichent dans les premières secondes. Le scan reste complet ; cette mémoire s'efface peu à peu.
- Bouton près de la minicarte : clic = fenêtre à deux onglets, Bilan (par défaut) et Debug, texte copiable ; clic maintenu + glisser = déplacement le long du bord de la minicarte. `/sde minimap` le masque ou le réaffiche.

## 1.34.0 — 2026-12-18 — fluidité avec AHPrice
- Plus de gels réguliers pendant le scan quand AHPrice est actif. AHPrice relit toute la liste de l'HDV à chaque page reçue pour enregistrer les prix ; avec les ≈ 50 pages d'armures vertes lues d'un seul tenant, il retraitait jusqu'à 25 000 lignes toutes les 1 à 2 secondes. SDE découpe maintenant les armures et armes vertes par niveau requis (recherches de 1 à 3 pages) : au banc d'essai, 6,5 fois moins de lignes relues au total et 2 500 lignes au plus d'un coup au lieu de 17 000. Durée du scan quasi inchangée, mêmes offres trouvées.
- Si l'HDV ignorait le filtre de niveau, SDE le détecte (première page identique d'une tranche à l'autre), lit la catégorie en une fois sans compter deux fois les mêmes lots, et s'en souvient pour les scans suivants.

## 1.33.3 — 2026-12-17 — correctif
- Le scan n'est plus interrompu par les recherches d'un objet précis (onglet Vendre de l'HDV, fiche d'un objet, autres addons) : elles ne touchent pas la liste lue par SDE, et SDE ne lit déjà que les réponses portant sur l'objet qu'il a demandé. Seules les recherches de type « parcourir » arrêtent encore le scan.
- La durée du scan est aussi notée quand il est interrompu (`/sde debug`).

## 1.33.2 — 2026-12-17 — mineure
- Cohabitation avec les autres addons d'HDV (Auctionator, ForeverProfiteer, Disenchantry, AHPrice) : si une autre recherche est lancée pendant le scan de SDE (autre addon ou barre de recherche de l'HDV), SDE arrête son scan proprement et l'indique, au lieu de lire des résultats qui ne sont pas les siens. Les offres déjà vérifiées restent affichées.
- Chaque objet doit être une arme ou une armure selon la catégorie lue ; sinon il est écarté (compteur dans `/sde debug`).

## 1.33.1 — 2026-12-17 — mineure
- Nom complet affiché : **Safe Disenchantment** (liste des addons, titre de la fenêtre, aide). SDE reste l'abréviation et le nom des commandes (`/sde`) et du dossier.
- Publication sur GitHub pour les tests : l'addon est dans le dossier `sde/` du dépôt (installation par Code → Download ZIP).
- Licence MIT (auteur : lemochizen).

## 1.33.0 — 2026-12-17 — mineure
- La confirmation d'achat achète exactement l'annonce et le prix affichés, même si une autre ligne a été sélectionnée entre-temps ; elle se ferme à la fermeture de l'HDV.
- Démarrage sûr avec des données sauvegardées abîmées ou modifiées à la main.
- Nettoyage pour la publication : README public, historique, licences tierces, en-tête du `.toc`.

## 1.32.0 — 2026-12-17 — mineure
- Refonte graphique dans le style Blizzard : cadre de l'HDV avec portrait, icônes d'objets, pièces d'or / argent / cuivre, lignes alternées, aide (i) à la place de la légende permanente. Retour automatique à un cadre simple si le modèle manque.

## 1.31.0 — 2026-12-17 — mineure
- Mémoire du scan fortement réduite : les pages de résultats sont lues ligne par ligne au lieu de recopier toute la liste à chaque page.

## 1.30.0 — 2026-12-17 — majeure
- Prix de référence des composants : le plus bas entre l'historique de SDE et le True Value d'AHPrice (`AHPriceAPI.GetTrueValue`).

## 1.29.0 — 2026-12-16 — majeure
- Prix de référence AHPrice préparé ; commande `/sde ahprice` (diagnostic de ce qu'AHPrice expose).

## 1.28.0 — 2026-12-16 — majeure
- Avec AHPrice : désenchantements réellement observés de chaque objet (10 au moins), utilisés s'ils valent moins que la table.
- Pause pendant le scan complet d'AHPrice ; recherches d'objet incomplètes complétées avant lecture.

## 1.27.0 — 2026-12-16 — majeure
- Marge fixe abaissée de 10 % à 5 % (prix ≤ 95 % de la valeur nette).

## 1.26.0 / 1.26.1 — 2026-12-16 — majeure
- Règle générale : un tirage à 10 % de chance ou moins ne peut jamais augmenter la valeur d'un objet.
- Relecture complète du code, code mort supprimé.

## 1.25.0 — 2026-12-16 — majeure
- Bleus ilvl 56+ évalués sur l'éclat (le cristal du Nexus à 0,5 % ne compte plus).
- Achats prioritaires sur l'HDV : lectures en pause au survol, à la sélection et pendant un achat ; achat retenu avec « Prêt » si l'HDV est occupé.

## 1.22.0 à 1.24.0 — 2026-12-16 — majeure
- Table de désenchantement recoupée avec DisenchantBuddy et AHPrice ; armes vertes ilvl 21-30 corrigées (Greater Magic Essence) ; règle de la valeur la plus basse.

## 1.17.0 à 1.21.0 — 2026-12-16
- Offres affichées pendant le scan, achat au double-clic, objets non désenchantables exclus (liste Molinari), bilan copiable, Échap, bouton « Revérifier », filtre par qualité.

## 1.10.0 à 1.16.0 — 2026-12-16
- Prix de référence des composants (médiane des visites), journal des achats et résultats réels (`/sde bilan`), gain minimum en or / argent / cuivre, tri par colonne, barre de progression, rachat au même prix.

## 1.0 à 1.9 — 2026-12-16
- Première version, adaptation à WoW Forever (navigation non triée), tables de désenchantement par niveau d'objet, achat immédiat uniquement, risque et pire cas, fenêtre de diagnostic.
