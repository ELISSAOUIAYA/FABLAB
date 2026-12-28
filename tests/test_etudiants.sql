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

-- 4. Creation d'un compte, connexion, desactivation (mot de passe d'essai fictif)
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_s inscriptions.statut%TYPE;
BEGIN
  pkg_comptes.creer_compte('Essai', 'Compte', 'essai.compte@example.com', 'Informatique', 'L3', 'MotDePasse#2026');
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'essai.compte@example.com';
  DBMS_OUTPUT.PUT_LINE('Bon mot de passe : ' || CASE WHEN pkg_comptes.authentifier('essai.compte@example.com', 'MotDePasse#2026') THEN 'accepte' ELSE 'REFUSE' END);
  DBMS_OUTPUT.PUT_LINE('Mauvais mot de passe : ' || CASE WHEN pkg_comptes.authentifier('essai.compte@example.com', 'autre') THEN 'ACCEPTE' ELSE 'refuse' END);
  pkg_gestion.changer_statut_compte(v_e, 'DESACTIVE');
  DBMS_OUTPUT.PUT_LINE('Compte desactive : ' || CASE WHEN pkg_comptes.authentifier('essai.compte@example.com', 'MotDePasse#2026') THEN 'ACCEPTE' ELSE 'refuse' END);
  SELECT MIN(id_groupe) INTO v_g FROM groupes;
  BEGIN
    pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Refus attendu : ' || SQLERRM);
  END;
  pkg_gestion.supprimer_etudiant(v_e);
  DBMS_OUTPUT.PUT_LINE('OK : compte cree puis supprime');
END;
/
-- 5. A lancer une seule fois (modifie les donnees) : desactiver un etudiant inscrit annule ses inscriptions
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_s inscriptions.statut%TYPE;
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'taha@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Diagnostic%' AND g.nom_groupe = 'Groupe 1';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('Inscription : ' || v_s);
  pkg_gestion.changer_statut_compte(v_e, 'DESACTIVE');
  BEGIN
    pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Refus attendu : ' || SQLERRM);
  END;
  pkg_gestion.changer_statut_compte(v_e, 'ACTIF');
END;
/
SELECT e.prenom, e.statut_compte, i.statut FROM etudiants e
  LEFT JOIN inscriptions i ON i.id_etudiant = e.id_etudiant WHERE e.email = 'taha@example.com';
