# Muscu QCM : contexte du projet

Site de révision personnel pour l'examen du cours **« Initiation à la musculation » (1re bac Ergo)**. Tout est en français.

- **Pas de base de données, rien d'enregistré** (demande de la propriétaire) : pas de Supabase, pas de `localStorage`. Les erreurs d'une série ne vivent que dans la page (bouton « Refaire mes erreurs »).
- Le PDF du cours n'est **pas** dans le dépôt (dépôt public) : seules les fiches retranscrites en texte sont dans `index.html`, sans les images.

## Fichiers
- `index.html` : tout le site (HTML, CSS, JS, aucune étape de build). Polices Barlow / Barlow Condensed (Google Fonts).

## Fonctionnement
- `EXOS` : les 40 fiches du cours (muscles, posture, consignes, respiration, rythme, charges filles/garçons, notes, page). Une ligne qui commence par `~` est trop générale pour servir de piège à une autre fiche : elle peut être une bonne réponse, jamais une mauvaise.
- `FAM` : famille de chaque muscle. Un muscle ne sert jamais de piège à un exercice qui a déjà un muscle de la même famille. **Tout nouveau muscle ajouté dans `EXOS` doit avoir une entrée dans `FAM`.**
- `GEN` : générateurs de questions à partir des fiches (M1 muscle sollicité, M2 liste de muscles → exercice, M3 muscle → exercice, M4 muscle non cité, M5 cocher tous les muscles, VF vrai/faux, P1 posture, C1 consigne, I1 reconnaître l'exercice, R1 respiration, R2 rythme, CH1 charge, CH2 charges → exercice, AS relier 2 ou 3 listes de muscles à leur exercice : question sans `options`, avec `q.assoc` = { exos, lignes }, affichée et corrigée à part). Gainage (`schema: true`) : pas de questions « muscle piège », ses muscles viennent d'un schéma.
- `QR` : questions rédigées avec explication (technique, squats, variantes de pompes, vocabulaire, règles générales).
- Tirage : chaque série mélange questions, propositions et ordre ; pas deux fois la même question dans une série, pas deux questions de suite sur le même exercice. Réglages : 10 / 20 / 40 / ∞ questions, thèmes, parties du corps ; bouton « S'entraîner sur cet exercice » dans chaque fiche. Boutons « Test muscles ↔ exercices uniquement » (accueil) et « Tester les muscles de mes fiches » (onglet Fiches) : `demarrer({ muscles: true })`, seul le thème Muscles.
- « Mes fiches » : on coche les fiches que l'on connaît (`S.connues`, ids d'`EXOS` plus `"memo"` pour « À retenir »), dans l'onglet Fiches, à la fin d'un entraînement sur une fiche ou sur l'accueil. En mode « Mes fiches », la série ne pose que des questions de ces fiches (une question liée à plusieurs fiches demande qu'elles soient toutes cochées ; une question sans fiche appartient à « À retenir ») et toutes les propositions (muscles, lignes de posture ou de consigne, noms d'exercices) viennent des fiches cochées (`PERIMETRE`, `dansPerimetre`, `assez`) : s'il en manque, la question a moins de propositions (au moins deux) ou n'est pas posée. Les questions rédigées qui citent d'autres exercices dans leurs propositions doivent lister ces fiches dans `exos`. Dans ce mode, jamais deux fois la même question : la série s'arrête quand il n'y a plus de question nouvelle et le bilan le dit. La sélection n'est pas enregistrée : elle s'efface au rechargement.
- Après chaque réponse : bonne réponse, explication, d'où viennent les pièges, fiche de l'exercice (section concernée surlignée).
