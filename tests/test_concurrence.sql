-- Executer bloc par bloc (selectionner puis F5), dans DEUX sessions.
-- Session 2 : ouvrir une feuille NON PARTAGEE (Ctrl+Maj+N). Autocommit desactive.

-- ETAPE 1, SESSION 1 : verrouiller le groupe a une place
SELECT id_groupe FROM groupes
 WHERE nom_groupe = 'Groupe 1'
   AND id_atelier = (SELECT id_atelier FROM ateliers WHERE titre LIKE 'Démonter%')
   FOR UPDATE;

-- ETAPE 2, SESSION 2 : doit rester bloquee
SET SERVEROUTPUT ON
DECLARE
  v_e NUMBER; v_g NUMBER; v_s VARCHAR2(10);
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'taha@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('Session 2 : ' || v_s);   -- attendu : EN_ATTENTE
END;
/

-- ETAPE 3, SESSION 1 : prend la derniere place et libere le verrou
SET SERVEROUTPUT ON
DECLARE
  v_e NUMBER; v_g NUMBER; v_s VARCHAR2(10);
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'lina@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('Session 1 : ' || v_s);   -- attendu : CONFIRMEE
END;
/

-- ETAPE 4, SESSION 1 : desistement, Taha doit etre promue
DECLARE
  v_i NUMBER; v_e NUMBER;
BEGIN
  SELECT i.id_inscription, i.id_etudiant INTO v_i, v_e
    FROM inscriptions i
    JOIN etudiants e ON e.id_etudiant = i.id_etudiant
    JOIN groupes g ON g.id_groupe = i.id_groupe
    JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE e.email = 'lina@example.com' AND a.titre LIKE 'Démonter%'
     AND g.nom_groupe = 'Groupe 1' AND i.statut = 'CONFIRMEE';
  pkg_inscription.annuler_inscription(v_i, v_e);
END;
/

-- ETAPE 5 : verification
SELECT e.prenom, i.statut
  FROM inscriptions i
  JOIN etudiants e ON e.id_etudiant = i.id_etudiant
  JOIN groupes g ON g.id_groupe = i.id_groupe
  JOIN ateliers a ON a.id_atelier = g.id_atelier
 WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1';
