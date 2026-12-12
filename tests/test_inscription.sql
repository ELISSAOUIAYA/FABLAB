-- Tests de la tache 2 (donnees de 07_donnees_test.sql).
-- Parties A a C : ne modifient rien.  Parties D a G : MODIFIENT les donnees
-- -> rechargez ensuite sql/07_donnees_test.sql pour revenir a l'etat initial.
SET SERVEROUTPUT ON

-- ===== A. Lectures =====
DECLARE
  v_e etudiants.id_etudiant%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('--- Ateliers');
  pkg_inscription.consulter_ateliers;
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'youssef@example.com';
  DBMS_OUTPUT.PUT_LINE('--- Statut de Youssef (attendu : ATTENTE | position 1)');
  pkg_inscription.consulter_statut(v_e);
  DBMS_OUTPUT.PUT_LINE('--- Presence');
  pkg_stats.afficher_participation;
END;
/

-- ===== B. Double inscription -> ORA-20001 attendu =====
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_s VARCHAR2(10);
BEGIN
  SELECT i.id_etudiant, i.id_groupe INTO v_e, v_g
    FROM inscriptions i JOIN etudiants e ON e.id_etudiant = i.id_etudiant
   WHERE e.email = 'youssef@example.com' AND i.statut = 'ATTENTE'
   FETCH FIRST 1 ROW ONLY;
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('ECHEC : aucun refus');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = -20001 THEN 'OK' ELSE 'ECHEC' END || ' (double inscription) : ' || SQLERRM);
END;
/

-- ===== C. Groupe ferme -> ORA-20002 attendu (groupe 2 de l'atelier 1 est FERME) =====
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_s VARCHAR2(10);
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'lina@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Anatomie%' AND g.nom_groupe = 'Groupe 2';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE('ECHEC : aucun refus');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = -20002 THEN 'OK' ELSE 'ECHEC' END || ' (groupe ferme) : ' || SQLERRM);
END;
/

-- ===== D. [MODIFIE LES DONNEES] Groupe complet -> EN_ATTENTE =====
-- Anatomie / Groupe 1 : capacite 2, deja Amine + Sara confirmes, Youssef en attente.
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_i inscriptions.id_inscription%TYPE;
  v_s VARCHAR2(10);
BEGIN
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'omar@example.com';
  SELECT g.id_groupe INTO v_g FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Anatomie%' AND g.nom_groupe = 'Groupe 1';
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_s = 'EN_ATTENTE' THEN 'OK' ELSE 'ECHEC' END || ' : Omar -> ' || v_s);
  SELECT id_inscription INTO v_i FROM inscriptions
   WHERE id_etudiant = v_e AND id_groupe = v_g AND statut = 'ATTENTE';
  DBMS_OUTPUT.PUT_LINE('Position de Omar : ' || pkg_inscription.f_position_attente(v_i) || ' (attendu : 2)');
END;
/

-- ===== E. [MODIFIE] Desistement d'un autre etudiant -> ORA-20006 attendu =====
DECLARE
  v_i inscriptions.id_inscription%TYPE;
  v_amine etudiants.id_etudiant%TYPE;
BEGIN
  SELECT id_etudiant INTO v_amine FROM etudiants WHERE email = 'amine@example.com';
  SELECT i.id_inscription INTO v_i
    FROM inscriptions i JOIN etudiants e ON e.id_etudiant = i.id_etudiant
   WHERE e.email = 'youssef@example.com' AND i.statut = 'ATTENTE'
   FETCH FIRST 1 ROW ONLY;
  pkg_inscription.annuler_inscription(v_i, v_amine);   -- Amine essaie d'annuler l'inscription de Youssef
  DBMS_OUTPUT.PUT_LINE('ECHEC : aucun refus');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = -20006 THEN 'OK' ELSE 'ECHEC' END || ' (pas son inscription) : ' || SQLERRM);
END;
/

-- ===== F. [MODIFIE] Desistement d'Amine -> Youssef (1er en attente) est promu =====
DECLARE
  v_i inscriptions.id_inscription%TYPE;
  v_e etudiants.id_etudiant%TYPE;
BEGIN
  SELECT i.id_inscription, i.id_etudiant INTO v_i, v_e
    FROM inscriptions i
    JOIN etudiants e ON e.id_etudiant = i.id_etudiant
    JOIN groupes g ON g.id_groupe = i.id_groupe
    JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE e.email = 'amine@example.com' AND a.titre LIKE 'Anatomie%'
     AND g.nom_groupe = 'Groupe 1' AND i.statut = 'CONFIRMEE';
  pkg_inscription.annuler_inscription(v_i, v_e);
  DBMS_OUTPUT.PUT_LINE('--- Etat apres desistement (attendu : Amine ANNULEE, Sara et Youssef CONFIRMEE, Omar ATTENTE position 1)');
  FOR r IN (SELECT e.prenom, i.id_inscription, i.statut
              FROM inscriptions i
              JOIN etudiants e ON e.id_etudiant = i.id_etudiant
              JOIN groupes g ON g.id_groupe = i.id_groupe
              JOIN ateliers a ON a.id_atelier = g.id_atelier
             WHERE a.titre LIKE 'Anatomie%' AND g.nom_groupe = 'Groupe 1'
             ORDER BY i.date_demande, i.id_inscription) LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD(r.prenom, 8) || RPAD(r.statut, 10) ||
      CASE WHEN r.statut = 'ATTENTE' THEN 'position ' || pkg_inscription.f_position_attente(r.id_inscription) END);
  END LOOP;
END;
/
-- Historique (attendu pour Youssef : INSCRIPTION puis PROMOTION) et notification
SELECT e.prenom, h.operation, h.ancien_statut, h.nouveau_statut
  FROM historique_inscriptions h
  JOIN inscriptions i ON i.id_inscription = h.id_inscription
  JOIN etudiants e ON e.id_etudiant = i.id_etudiant
  JOIN groupes g ON g.id_groupe = i.id_groupe
  JOIN ateliers a ON a.id_atelier = g.id_atelier
 WHERE a.titre LIKE 'Anatomie%' AND g.nom_groupe = 'Groupe 1'
 ORDER BY h.id_historique;
SELECT message FROM notifications n JOIN etudiants e ON e.id_etudiant = n.id_etudiant
 WHERE e.email = 'youssef@example.com' ORDER BY n.id_notification DESC FETCH FIRST 1 ROW ONLY;

-- ===== G. [MODIFIE] Deuxieme annulation de la meme inscription -> ORA-20007 attendu =====
DECLARE
  v_i inscriptions.id_inscription%TYPE;
  v_e etudiants.id_etudiant%TYPE;
BEGIN
  SELECT i.id_inscription, i.id_etudiant INTO v_i, v_e
    FROM inscriptions i
    JOIN etudiants e ON e.id_etudiant = i.id_etudiant
    JOIN groupes g ON g.id_groupe = i.id_groupe
    JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE e.email = 'amine@example.com' AND a.titre LIKE 'Anatomie%'
     AND g.nom_groupe = 'Groupe 1' AND i.statut = 'ANNULEE';
  pkg_inscription.annuler_inscription(v_i, v_e);
  DBMS_OUTPUT.PUT_LINE('ECHEC : aucun refus');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = -20007 THEN 'OK' ELSE 'ECHEC' END || ' (deja annulee) : ' || SQLERRM);
END;
/
-- RG10 : la suppression physique est interdite -> ORA-20008 attendu
BEGIN
  DELETE FROM inscriptions WHERE statut = 'ANNULEE';
  DBMS_OUTPUT.PUT_LINE('ECHEC : suppression acceptee');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = -20008 THEN 'OK' ELSE 'ECHEC' END || ' (RG10) : ' || SQLERRM);
END;
/
-- >>> Rechargez sql/07_donnees_test.sql pour revenir a l'etat initial <<<
