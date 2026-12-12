-- ================================================================
-- TEST DE LA DERNIERE PLACE : DEUX SESSIONS ORACLE
-- Prerequis : donnees de 07_donnees_test.sql (Demonter / Groupe 1 : capacite 1, vide).
-- Session 1 = cette feuille.  Session 2 = feuille NON PARTAGEE (Ctrl+Maj+N),
-- autocommit desactive. Executer chaque bloc (selectionner puis F5) DANS L'ORDRE.
-- Principe : la session 1 tient le verrou du groupe ; la session 2 demande la place
-- et doit RESTER BLOQUEE tant que la session 1 n'a pas fini.
-- ================================================================

-- ETAPE 0, SESSION 1 : le groupe est vide (attendu : capacite 1, confirmes 0, attente 0)
SELECT g.capacite,
       COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) AS confirmes,
       COUNT(CASE WHEN i.statut = 'ATTENTE'   THEN 1 END) AS attente
  FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
  LEFT JOIN inscriptions i ON i.id_groupe = g.id_groupe
 WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1'
 GROUP BY g.capacite;

-- ETAPE 1, SESSION 1 : verrouiller le groupe (ne PAS faire COMMIT)
SELECT id_groupe FROM groupes
 WHERE nom_groupe = 'Groupe 1'
   AND id_atelier = (SELECT id_atelier FROM ateliers WHERE titre LIKE 'Démonter%')
   FOR UPDATE;

-- ETAPE 2, SESSION 2 : Sara demande la derniere place -> la session RESTE BLOQUEE
SET SERVEROUTPUT ON
DECLARE
  v_e NUMBER; v_g NUMBER; v_s VARCHAR2(10);
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'sara@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('Session 2 : ' || v_s);   -- attendu : EN_ATTENTE
END;
/

-- ETAPE 3, SESSION 1 : Amine prend la derniere place, le COMMIT libere le verrou
--                      -> la session 2 se debloque et affiche EN_ATTENTE
SET SERVEROUTPUT ON
DECLARE
  v_e NUMBER; v_g NUMBER; v_s VARCHAR2(10);
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'amine@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('Session 1 : ' || v_s);   -- attendu : CONFIRMEE
END;
/

-- ETAPE 3 bis, n'importe quelle session : UNE SEULE confirmee (attendu : capacite 1, confirmes 1, attente 1)
SELECT g.capacite,
       COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) AS confirmes,
       COUNT(CASE WHEN i.statut = 'ATTENTE'   THEN 1 END) AS attente
  FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
  LEFT JOIN inscriptions i ON i.id_groupe = g.id_groupe
 WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1'
 GROUP BY g.capacite;

-- ETAPE 4, SESSION 1 : Amine se desiste -> Sara est promue dans la MEME transaction
DECLARE
  v_i NUMBER; v_e NUMBER;
BEGIN
  SELECT i.id_inscription, i.id_etudiant INTO v_i, v_e
    FROM inscriptions i
    JOIN etudiants e ON e.id_etudiant = i.id_etudiant
    JOIN groupes g ON g.id_groupe = i.id_groupe
    JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE e.email = 'amine@example.com' AND a.titre LIKE 'Démonter%'
     AND g.nom_groupe = 'Groupe 1' AND i.statut = 'CONFIRMEE';
  pkg_inscription.annuler_inscription(v_i, v_e);
END;
/

-- ETAPE 5 : verification (attendu : Amine ANNULEE, Sara CONFIRMEE)
SELECT e.prenom, i.statut
  FROM inscriptions i
  JOIN etudiants e ON e.id_etudiant = i.id_etudiant
  JOIN groupes g ON g.id_groupe = i.id_groupe
  JOIN ateliers a ON a.id_atelier = g.id_atelier
 WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1'
 ORDER BY i.id_inscription;

-- Journal (attendu : Amine INSCRIPTION, Sara INSCRIPTION, Amine DESISTEMENT, Sara PROMOTION)
SELECT e.prenom, h.operation, h.ancien_statut, h.nouveau_statut
  FROM historique_inscriptions h
  JOIN inscriptions i ON i.id_inscription = h.id_inscription
  JOIN etudiants e ON e.id_etudiant = i.id_etudiant
  JOIN groupes g ON g.id_groupe = i.id_groupe
  JOIN ateliers a ON a.id_atelier = g.id_atelier
 WHERE a.titre LIKE 'Démonter%' AND g.nom_groupe = 'Groupe 1'
 ORDER BY h.id_historique;

-- Pour rejouer le test : relancer sql/07_donnees_test.sql
