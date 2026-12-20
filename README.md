# Samedis du FABLAB
Mini projet Bases de Donnees avancees (Oracle PL/SQL + APEX).

## Equipe (a completer)
| Personne | Nom | Role |
|---|---|---|
| 1 | | Base de donnees et gestion |
| 2 | | Inscriptions et concurrence |
| 3 | | Interface APEX |
| 4 | | Statistiques, notifications, rapport |

## Installation (SQL Developer, utilisateur fablab, F5)
- Schema vide : sql/install.sql
- Pour recommencer de zero : sql/00_reset.sql puis sql/install.sql (efface les donnees)

## Tests
test_gestion.sql, test_inscription.sql, test_concurrence.sql (dossier tests)

## Travail sur main, une personne a la fois
Ordre : 1, 2, 3, 4. Avant : git pull. Apres : git add, commit, push.
Pas de mots de passe ni de donnees reelles dans le depot.

Securite (roles base de donnees) : sql/11_securite_admin.sql (ADMIN) puis sql/11_securite_fablab.sql (FABLAB). Test : tests/test_privileges.sql
