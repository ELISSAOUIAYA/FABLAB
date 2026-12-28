SET SERVEROUTPUT ON
-- Test de la purge automatique avec un compte d'essai vieilli artificiellement
BEGIN
  pkg_comptes.creer_compte('Vieux', 'Compte', 'vieux.compte@example.com', 'Informatique', 'L2', 'MotDePasse#2026');
END;
/
UPDATE etudiants SET date_creation_compte = SYSDATE - 100 WHERE email = 'vieux.compte@example.com';
COMMIT;
SELECT email, TRUNC(SYSDATE - date_creation_compte) AS jours FROM etudiants WHERE email = 'vieux.compte@example.com';
BEGIN
  pkg_comptes.purger_comptes_inactifs(90);   -- affiche : 1 compte(s) inactif(s) supprime(s)
END;
/
SELECT COUNT(*) AS reste FROM etudiants WHERE email = 'vieux.compte@example.com';   -- attendu : 0
-- Verifier la tache planifiee
SELECT job_name, enabled, TO_CHAR(next_run_date, 'DD/MM/YYYY HH24:MI') AS prochaine FROM user_scheduler_jobs;
