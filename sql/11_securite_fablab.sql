-- A executer avec l'utilisateur FABLAB, APRES 11_securite_admin.sql.
-- Principe : aucun droit INSERT / UPDATE / DELETE direct. Toute modification passe par les packages.

-- Role etudiant : consulter les ateliers et les groupes, s'inscrire et se desister
GRANT SELECT  ON ateliers        TO role_etudiant;
GRANT SELECT  ON groupes         TO role_etudiant;
GRANT SELECT  ON v_stats_groupes TO role_etudiant;
GRANT EXECUTE ON pkg_inscription TO role_etudiant;

-- Role responsable : tout consulter, gerer par les packages
GRANT SELECT ON etudiants               TO role_responsable;
GRANT SELECT ON ateliers                TO role_responsable;
GRANT SELECT ON groupes                 TO role_responsable;
GRANT SELECT ON inscriptions            TO role_responsable;
GRANT SELECT ON historique_inscriptions TO role_responsable;
GRANT SELECT ON presences               TO role_responsable;
GRANT SELECT ON notifications           TO role_responsable;
GRANT SELECT ON v_stats_groupes         TO role_responsable;
GRANT EXECUTE ON pkg_gestion            TO role_responsable;
GRANT EXECUTE ON pkg_stats              TO role_responsable;
GRANT EXECUTE ON pkg_inscription        TO role_responsable;

-- Verification
SELECT grantee, table_name, privilege FROM user_tab_privs_made
 WHERE grantee IN ('ROLE_ETUDIANT','ROLE_RESPONSABLE') ORDER BY grantee, table_name;
