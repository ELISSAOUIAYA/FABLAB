CREATE OR REPLACE PACKAGE pkg_stats AS
  PROCEDURE pointer_presence(p_id_inscription IN NUMBER, p_present IN VARCHAR2);
  FUNCTION f_taux_presence(p_id_atelier IN NUMBER) RETURN NUMBER;
  PROCEDURE afficher_participation;
END pkg_stats;
/
CREATE OR REPLACE PACKAGE BODY pkg_stats AS

  -- Enregistre la presence ou l'absence d'un inscrit confirme.
  PROCEDURE pointer_presence(p_id_inscription IN NUMBER, p_present IN VARCHAR2) IS
    v_statut inscriptions.statut%TYPE;
  BEGIN
    IF p_present IS NULL OR p_present NOT IN ('O','N') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Valeur attendue : O ou N.');
    END IF;
    SELECT statut INTO v_statut FROM inscriptions
     WHERE id_inscription = p_id_inscription FOR UPDATE;
    IF v_statut <> 'CONFIRMEE' THEN
      RAISE_APPLICATION_ERROR(-20004, 'Seule une inscription confirmee peut etre pointee.');
    END IF;
    MERGE INTO presences p
    USING (SELECT p_id_inscription AS id_inscription FROM dual) s
       ON (p.id_inscription = s.id_inscription)
     WHEN MATCHED THEN UPDATE SET p.present = p_present, p.date_pointage = SYSDATE
     WHEN NOT MATCHED THEN INSERT (id_inscription, present) VALUES (s.id_inscription, p_present);
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20003, 'Inscription introuvable.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END pointer_presence;

  -- Renvoie le taux de presence d'un atelier (NULL sans pointage).
  FUNCTION f_taux_presence(p_id_atelier IN NUMBER) RETURN NUMBER IS
    v_taux NUMBER;
  BEGIN
    SELECT ROUND(100 * SUM(CASE WHEN p.present = 'O' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 1)
      INTO v_taux
      FROM presences p
      JOIN inscriptions i ON i.id_inscription = p.id_inscription
      JOIN groupes g ON g.id_groupe = i.id_groupe
     WHERE g.id_atelier = p_id_atelier AND i.statut = 'CONFIRMEE';
    RETURN v_taux;
  END f_taux_presence;

  -- Affiche le taux de presence de chaque atelier.
  PROCEDURE afficher_participation IS
    CURSOR c_ateliers IS SELECT id_atelier, titre FROM ateliers ORDER BY id_atelier;
    r_atelier c_ateliers%ROWTYPE;
    v_taux    NUMBER;
  BEGIN
    OPEN c_ateliers;
    LOOP
      FETCH c_ateliers INTO r_atelier;
      EXIT WHEN c_ateliers%NOTFOUND;
      v_taux := f_taux_presence(r_atelier.id_atelier);
      DBMS_OUTPUT.PUT_LINE(r_atelier.titre || ' : ' ||
        CASE WHEN v_taux IS NULL THEN 'pas encore de pointage' ELSE v_taux || '% de presence' END);
    END LOOP;
    CLOSE c_ateliers;
  END afficher_participation;

END pkg_stats;
/
