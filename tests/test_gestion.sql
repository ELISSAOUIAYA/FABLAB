SET SERVEROUTPUT ON
DECLARE
  v_a ateliers.id_atelier%TYPE;
  v_g groupes.id_groupe%TYPE;
BEGIN
  pkg_gestion.ajouter_atelier('Atelier temporaire', v_a);
  pkg_gestion.creer_groupe(v_a, 'Groupe 1', DATE '2027-02-06', 5, v_g);
  pkg_gestion.modifier_atelier(v_a, 'Atelier temporaire modifie');
  pkg_gestion.changer_statut_groupe(v_g, 'FERME');
  pkg_gestion.afficher_groupes(v_a);
  pkg_gestion.supprimer_atelier(v_a);
  DBMS_OUTPUT.PUT_LINE('OK : cycle complet');
END;
/
-- Doit echouer avec ORA-20004 (atelier avec inscriptions)
DECLARE
  v_a ateliers.id_atelier%TYPE;
BEGIN
  SELECT MIN(g.id_atelier) INTO v_a
    FROM groupes g JOIN inscriptions i ON i.id_groupe = g.id_groupe;
  IF v_a IS NULL THEN
    RAISE_APPLICATION_ERROR(-20003, 'Aucune inscription : rechargez les donnees de test.');
  END IF;
  pkg_gestion.supprimer_atelier(v_a);
END;
/
-- Doit echouer avec ORA-20005 (capacite 1 < 2 confirmes)
DECLARE
  v_g groupes.id_groupe%TYPE;
BEGIN
  SELECT MIN(id_groupe) INTO v_g FROM inscriptions;
  IF v_g IS NULL THEN
    RAISE_APPLICATION_ERROR(-20003, 'Aucune inscription : rechargez les donnees de test.');
  END IF;
  pkg_gestion.modifier_capacite(v_g, 1);
END;
/
-- Consultations du responsable
DECLARE
  v_g groupes.id_groupe%TYPE;
BEGIN
  SELECT MIN(id_groupe) INTO v_g FROM inscriptions;
  IF v_g IS NULL THEN
    RAISE_APPLICATION_ERROR(-20003, 'Aucune inscription : rechargez les donnees de test.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('--- Inscrits');   pkg_gestion.afficher_inscrits(v_g);
  DBMS_OUTPUT.PUT_LINE('--- Attente');    pkg_gestion.afficher_attente(v_g);
  DBMS_OUTPUT.PUT_LINE('--- Desistes');   pkg_gestion.afficher_desistes(v_g);
  DBMS_OUTPUT.PUT_LINE('Places : ' || pkg_gestion.f_places_disponibles(v_g));
  DBMS_OUTPUT.PUT_LINE('--- Statistiques'); pkg_gestion.afficher_statistiques;
  DBMS_OUTPUT.PUT_LINE('--- Demande');    pkg_gestion.afficher_ateliers_demandes;
END;
/
