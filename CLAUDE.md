# Mes révisions : contexte du projet

Site d’étude personnel (1re bac ergo, Haute École Condorcet), pensé d’abord pour le téléphone. Il remplace l’ancien site « Muscu QCM » (cours de musculation terminé, retiré à la demande de la propriétaire). Tout est en français. Il doit pouvoir accueillir plusieurs cours.

## Choix de la propriétaire
- **Progression enregistrée dans le navigateur** (`localStorage`, clé `revisions.v1`) : XP, niveau, série de jours, objectif du jour, résultats par question et par schéma. Rien n’est envoyé ailleurs, pas de base de données.
- **Les schémas du cours sont dans le dépôt** (images JPEG dans `cours/<id>/`), même si le dépôt est public : choix explicite de la propriétaire.
- Pas de tics d’écriture IA dans les textes du site.

## Fichiers
- `index.html` : tout le site (HTML, CSS, JS, aucune étape de build). Polices Baloo 2 + Nunito (Google Fonts). Palette pastel, thème clair et sombre (`light-dark`).
- `cours/liste.json` : liste des cours affichés à l’accueil (`id`, `fichier`, `titre`, `court`, `matiere`, `couleur` parmi lavande, menthe, peche, beurre, ciel).
- `cours/<id>.json` : un cours. `cours/<id>/` : ses images de schémas.

## Format d’un cours (`cours/<id>.json`)
- `chapitres` : `[{id, titre, court}]`.
- `fiches` : `[{chap, titre, blocs}]`, blocs `{t:"p"|"key"|"ul"|"tab", x | h,r}` (`tab` à plus de 2 colonnes s’empile sur téléphone).
- `tables` : données structurées (muscles, artères, ligaments, articulations). `cle` = champ du nom, `champs` = `[{k, l, q, rq}]` : `q` génère « nom → valeur », `rq` « valeur → nom » (gabarits `{champ}`). Chaque ligne donne aussi un vrai/faux généré et des associations. Les tables s’affichent comme cartes dans les fiches (`sections` pour les regrouper). Pour les muscles, `D` (nom avec article) est ajouté au build.
- `associations` : `[{titre, chap, paires:[[gauche, droite]]}]`.
- `questions` : QCM rédigés `{chap, q, r:[bonne, fausses…]}` ou vrai/faux `{chap, vf:true, q, v, e}`.
- `schemas` : `{id, page, img, w, h, chap, titre, mode}` ; `mode:"masques"` avec `boites` (cases [x,y,l,h] en fractions de l’image, posées automatiquement sur les légendes écrites), `mode:"numeros"` avec `legende` ([numéro, nom]) qui génère « Que désigne le n° X ? », `mode:"observer"` (pas de légende). Option `place` : voir « Placer les étiquettes ».

## Fonctionnement
- Navigation par ancre : `#<id-cours>`, `-fiches`, `-jouer`, `-schemas`. Barre d’onglets en bas.
- Jeux : quiz mélangé, QCM seuls, vrai/faux éclair (60 s, record), associations (5 paires), défi coupes, revoir mes erreurs. Nombre de questions au choix (stepper ± 5, préréglages 10 à 100, « Toutes »), retenu dans `revisions.n`.
- **Jamais les mêmes questions** (demande de la propriétaire) : le tirage prend d’abord les questions jamais posées, puis les plus anciennes (`S.q[id].t`). Une seule question par notion (`g` = table + ligne + champ) dans une série. Une question est « maîtrisée » après 2 réussites.
- **Questions précises** (demande de la propriétaire) : gabarits en phrases complètes avec article (`D`, `d`, `de` pour les muscles), titre du schéma dans les questions de coupe. Les pièges trop proches de la bonne réponse sont écartés (`sim`) et une question inverse n’est pas posée si plusieurs lignes ont la même valeur. Après chaque réponse : bonne réponse + fiche de l’élément.
- Schémas : zoom à deux doigts ou + / −, cases à toucher pour révéler, mode « Entraînement » (une case orange à la fois, « Je savais / À revoir »).
- **Placer les étiquettes** (demande de la propriétaire : elle retient en associant des noms à des endroits, pas en lisant) : schémas avec `place` = `[{t, r:[x,y,l,h], n?, b?}]` (cases relevées à la main pour les coupes numérotées, groupes de cases de légende pour les os). On touche un nom dans la réserve puis l’endroit ; séries de 6 ; score du premier coup dans `S.m[id+':p']`. Accès : bouton 🎯 dans le schéma, jeu « Placer sur les schémas », tuile de l’accueil du cours. Schémas concernés : p02, p03, p04, p09 et toutes les coupes numérotées (p10, p32 à p41).

## Mon cabinet (jeu incrémental, demande de la propriétaire : un clicker où l’XP sert à quelque chose)
- Vue globale `#cabinet` (onglet 🏥 de la barre, bouton ✨ de l’en-tête, carte sur l’accueil et l’accueil du cours). État dans `S.g` (même clé `revisions.v1`), XP dépensée dans `S.spent` : solde = `S.xp − S.spent` (`bal()`), le niveau reste calculé sur `S.xp`.
- On clique la main (« soigner un patient ») pour gagner des €. `GENS` : 10 métiers/équipements qui rapportent des €/s, **embauchés avec l’argent** (prix ×1,15 par achat).
- **Tout le reste se paie en XP, ou en argent pour le double** (demande de la propriétaire) : prix de base en XP (`x`), prix en € = `2 × XP × rate()` avec `rate() = max(5, 10 s de revenus de base)` (`eurOf`), affiché « 1 ✨ revient à N € ». Concerne : déblocage des métiers (`xp` de `GENS`), améliorations `UPS` (×2 par métier à 1/5/25/50/100 exemplaires, XP = (10 + 10 × rang) × 1/2/4/8/15 ; améliorations de clic `CUPS`), formation `XPU` à niveaux, boutique. Boutons `payBtns(k)` avec `k` = `l:` déblocage, `u:` amélioration, `f:` formation, `i:` joker, `t:` couleur.
- **Boutique** (autre utilité de l’XP et de l’argent) : jokers `INV` rangés dans `S.g.inv` — 50/50 et Passer dans les QCM du quiz, Seconde chance proposée après une erreur dans un QCM (la question reste comptée comme ratée), +15 s au vrai/faux éclair, Indice sur les schémas à placer (la case ne compte plus « du premier coup »). Une bonne réponse avec joker rapporte 5 XP. Couleurs du site `THEMES` (achat unique, `S.g.th`, `S.g.cur`, `applyTheme()` change `--lav`, `--lav2`, `--deep`).
- **Lien avec les révisions** : chaque bonne réponse ajoute 20 s (+5 s par niveau de Concentration) au boost ×2 des revenus (réserve max 30 min + 10 min par niveau) ; entraînement « Je savais » et placement réussi du premier coup : 10 s ; paire d’associations : 8 s.
- Gains hors ligne à 50 % (+10 %/niveau de Gestion) pendant 4 h max (+1 h/niveau). Étoiles VIP 🌟 aléatoires sur la vue cabinet (gain, frénésie ×7, clics ×10). Succès `ACH` (jeu + révisions) : +2 % chacun. Diplôme (prestige) dès 1 M € gagnés : remise à zéro des €, de l’équipe et des améliorations, +10 % par diplôme, on garde déblocages, formation, jokers, couleurs et succès.

## Mon animal (demande de la propriétaire : l’argent doit servir à s’occuper d’un animal, une vraie utilité motivante)
- Vue globale `#animal` (onglet 🐾 de la barre, carte en haut de l’accueil). État dans `S.pet` : espèce `sp` (chat, chien, lapin, panda, renard, dessins SVG maison dans `petSVG`), `name`, jauges `faim`, `joie`, `prop` (0–100), `love` (croissance), `own`/`wear` (accessoires par emplacement tête/visage/cou), `decs`/`decor` (décors `sceneSVG`), `cud` (câlins du jour).
- Les jauges baissent avec le temps, même site fermé (`petDecay` : faim −3/h, propreté −2/h, joie −2/h, −4/h si faim ou propreté < 25). Il ne meurt jamais, ne tombe jamais malade.
- **L’argent du cabinet** paie les soins `CARE` (gamelle, friandise, festin, toilettage, bain, balle, peluche), prix = max(base, N s de revenus). Câlin gratuit, 3 par jour. Accessoires `ACC` et décors `DECOR` : en XP ou en argent pour le double (`a:`, `d:` dans `payBtns`), la couronne demande le stade Adulte.
- **Lien avec les révisions** : bonne réponse +1 joie et +1 croissance (si faim ≥ 25), objectif du jour +15 joie et +10 croissance. Stades `STAGES` : Bébé, Jeune (150), Ado (500), Adulte (1 200).
- **Bonus** : revenus du cabinet × (1 + 0,3 × plus petite jauge / 100) dans `baseMult()` ; si les 3 jauges ≥ 70 %, XP × 1,1 dans `addXP`. Succès liés à l’animal (`pet1`, `pet2`, `pet3`).

## Ajouter un cours
1. Écrire `cours/<id>.json` au format ci-dessus, images dans `cours/<id>/`.
2. Ajouter l’entrée dans `cours/liste.json`.
