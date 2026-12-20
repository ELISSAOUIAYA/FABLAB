-- Creer deux connexions SQL Developer (meme wallet) : etudiant_demo et responsable_demo.

-- ===== Connecte en etudiant_demo =====
SELECT COUNT(*) FROM fablab.ateliers;              -- autorise
SELECT * FROM fablab.etudiants;                    -- ORA-00942 (pas de droit)
SELECT * FROM fablab.inscriptions;                 -- ORA-00942
DELETE FROM fablab.groupes;                        -- ORA-00942 ou ORA-01031
BEGIN fablab.pkg_gestion.cloturer_atelier(1); END; -- PLS-00201 (pas de droit EXECUTE)
/

-- ===== Connecte en responsable_demo =====
SELECT COUNT(*) FROM fablab.etudiants;             -- autorise
DELETE FROM fablab.inscriptions;                   -- ORA-01031 : modification directe interdite
SET SERVEROUTPUT ON
BEGIN fablab.pkg_gestion.afficher_statistiques; END; -- autorise
/

-- ===== Demonstration de REVOKE (connecte en FABLAB) =====
REVOKE SELECT ON ateliers FROM role_etudiant;      -- etudiant_demo n'a plus acces
GRANT  SELECT ON ateliers TO role_etudiant;        -- retablir

-- ===== Nettoyage eventuel (connecte en ADMIN) =====
-- DROP USER etudiant_demo; DROP USER responsable_demo;
-- DROP ROLE role_etudiant; DROP ROLE role_responsable;
