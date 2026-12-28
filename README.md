# Samedis du FABLAB

Mini projet Bases de donnees avancees (Master DevOps et Cloud Computing).
Application d'inscription aux ateliers du FABLAB : Oracle PL/SQL et interface Oracle APEX.


## Contenu du depot
| Dossier | Contenu |
|---|---|
| sql | Scripts de la base : tables, packages, triggers, donnees de test, securite, tache planifiee |
| tests | Scripts de test (gestion, inscription, concurrence, liste d'attente, etudiants, comptes, privileges) |
| docs | MCD, cas d'utilisation, exceptions, repartition des taches, captures |
| apex | Export de l'application APEX et feuille de style |
| livrables | Rapport et presentation |

## Objets de la base
- 7 tables : etudiants, ateliers, groupes, inscriptions, historique_inscriptions, presences, notifications
- 4 packages : pkg_inscription, pkg_gestion, pkg_stats, pkg_comptes
- 3 triggers : trg_insc_historique, trg_insc_no_delete, trg_notif_inscription
- 1 vue : v_stats_groupes ; 1 fonction et 1 procedure : f_taux_remplissage_global, p_liste_places_libres
- 1 tache planifiee : JOB_PURGE_COMPTES
- Codes d'erreur applicatifs -20001 a -20010 (voir docs/exceptions.md)

## Installation (SQL Developer, touche F5 pour executer un script)
1. Connecte en ADMIN : sql/00_droits_admin.sql
2. Connecte en FABLAB : sql/install.sql, puis sql/13_job_purge.sql
3. Roles de base de donnees : sql/11_securite_admin.sql (ADMIN) puis sql/11_securite_fablab.sql (FABLAB)
4. Pour recommencer : sql/00_reset.sql puis sql/install.sql (efface les donnees)

## Application APEX
Creer un espace de travail sur le schema FABLAB, importer apex/f100.sql, creer les comptes et attribuer les roles ETUDIANT et RESPONSABLE.

## Tests
Les scripts du dossier tests se lancent apres install.sql. La derniere place avec deux sessions se fait avec tests/test_concurrence.sql.
