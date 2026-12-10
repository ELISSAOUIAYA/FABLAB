SET SERVEROUTPUT ON
DECLARE
  v_e etudiants.id_etudiant%TYPE;
BEGIN
  pkg_inscription.consulter_ateliers;
  SELECT id_etudiant INTO v_e FROM etudiants WHERE email = 'youssef@example.com';
  DBMS_OUTPUT.PUT_LINE('--- Statut de Youssef');
  pkg_inscription.consulter_statut(v_e);
  DBMS_OUTPUT.PUT_LINE('--- Presence');
  pkg_stats.afficher_participation;
END;
/
-- Doit echouer avec ORA-20001 (double inscription)
DECLARE
  v_e etudiants.id_etudiant%TYPE;
  v_g groupes.id_groupe%TYPE;
  v_s inscriptions.statut%TYPE;
BEGIN
  SELECT i.id_etudiant, i.id_groupe INTO v_e, v_g
    FROM inscriptions i JOIN etudiants e ON e.id_etudiant = i.id_etudiant
   WHERE e.email = 'youssef@example.com' AND i.statut = 'ATTENTE'
   FETCH FIRST 1 ROW ONLY;
  pkg_inscription.inscrire_etudiant(v_e, v_g, v_s);
END;
/
