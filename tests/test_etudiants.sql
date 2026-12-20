SET SERVEROUTPUT ON
-- 1. Ajout d'un etudiant sans profil complet
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_s inscriptions.statut%TYPE;
BEGIN
  pkg_gestion.ajouter_etudiant('Essai', 'Profil', 'essai.profil@example.com', NULL, NULL, v_e);
  SELECT MIN(id_groupe) INTO v_g FROM groupes;
  BEGIN
    pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);  -- doit echouer : ORA-20009
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Refus attendu : ' || SQLERRM);
  END;
  pkg_inscription.modifier_profil(v_e, 'Informatique', 'L3');
  DBMS_OUTPUT.PUT_LINE('Profil complet : ' || pkg_inscription.f_profil_complet(v_e));
  pkg_gestion.supprimer_etudiant(v_e);                 -- aucune inscription : suppression acceptee
  DBMS_OUTPUT.PUT_LINE('OK : etudiant ajoute puis supprime');
END;
/
-- 2. Doit echouer avec ORA-20004 : etudiant ayant des inscriptions
DECLARE
  v_e etudiants.id_etudiant%TYPE;
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'amine@example.com';
  pkg_gestion.supprimer_etudiant(v_e);
END;
/
-- 3. Notifications
SELECT e.prenom, n.lue, n.message FROM notifications n
  JOIN etudiants e ON e.id_etudiant = n.id_etudiant
 WHERE e.email = 'youssef@example.com' ORDER BY n.id_notification;
