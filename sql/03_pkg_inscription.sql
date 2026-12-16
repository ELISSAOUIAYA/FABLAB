CREATE OR REPLACE PACKAGE BODY pkg_inscription AS

  -- Promeut les premiers etudiants en attente tant qu'il reste des places.
  -- Ordre : date de demande puis identifiant (RG07). Sans COMMIT : c'est
  -- l'appelant (annuler_inscription, modifier_capacite) qui termine la transaction.
  PROCEDURE promouvoir_attente(p_id_groupe IN NUMBER) IS
    CURSOR c_attente(p_g inscriptions.id_groupe%TYPE) IS
      SELECT id_inscription FROM inscriptions
       WHERE id_groupe = p_g AND statut = 'ATTENTE'
       ORDER BY date_demande, id_inscription
         FOR UPDATE;
    r_att      c_attente%ROWTYPE;
    v_capacite groupes.capacite%TYPE;
    v_nb       PLS_INTEGER;
  BEGIN
    SELECT capacite INTO v_capacite FROM groupes WHERE id_groupe = p_id_groupe FOR UPDATE;
    SELECT COUNT(*) INTO v_nb FROM inscriptions
     WHERE id_groupe = p_id_groupe AND statut = 'CONFIRMEE';
    OPEN c_attente(p_id_groupe);
    WHILE v_nb < v_capacite LOOP
      FETCH c_attente INTO r_att;
      EXIT WHEN c_attente%NOTFOUND;
      UPDATE inscriptions SET statut = 'CONFIRMEE' WHERE id_inscription = r_att.id_inscription;
      v_nb := v_nb + 1;
    END LOOP;
    CLOSE c_attente;
  END promouvoir_attente;

  -- p_statut (OUT) : 'CONFIRMEE' ou 'EN_ATTENTE'  (valeurs demandees par le PDF).
  -- En base, une inscription en attente a le statut 'ATTENTE'.
  PROCEDURE inscrire_etudiant(p_id_etudiant IN NUMBER, p_id_groupe IN NUMBER, p_statut OUT VARCHAR2) IS
    e_deja_inscrit EXCEPTION;
    e_ferme        EXCEPTION;
    e_meme_atelier EXCEPTION;
    r_groupe       groupes%ROWTYPE;
    v_id           etudiants.id_etudiant%TYPE;
    v_nb           PLS_INTEGER;
    v_statut_insc  inscriptions.statut%TYPE;
    -- Heure reelle de la demande, prise AVANT l'attente eventuelle du verrou (RG07)
    v_demande      inscriptions.date_demande%TYPE := SYSTIMESTAMP;
  BEGIN
    SAVEPOINT sp_inscrire;
    p_statut := NULL;
    -- Le verrou serialise les demandes sur le meme groupe
    SELECT * INTO r_groupe FROM groupes WHERE id_groupe = p_id_groupe FOR UPDATE;
    -- Verrou sur l'etudiant : deux demandes simultanees du meme etudiant sont serialisees
    SELECT id_etudiant INTO v_id FROM etudiants WHERE id_etudiant = p_id_etudiant FOR UPDATE;
    IF r_groupe.statut = 'FERME' THEN
      RAISE e_ferme;
    END IF;
    SELECT COUNT(*) INTO v_nb FROM inscriptions
     WHERE id_etudiant = p_id_etudiant AND id_groupe = p_id_groupe AND statut <> 'ANNULEE';
    IF v_nb > 0 THEN
      RAISE e_deja_inscrit;
    END IF;
    
    -- Un seul groupe actif par atelier
    SELECT COUNT(*) INTO v_nb
      FROM inscriptions i JOIN groupes g ON g.id_groupe = i.id_groupe
     WHERE i.id_etudiant = p_id_etudiant AND g.id_atelier = r_groupe.id_atelier
       AND i.id_groupe <> p_id_groupe AND i.statut <> 'ANNULEE';
    IF v_nb > 0 THEN
    END IF;
    SELECT COUNT(*) INTO v_nb FROM inscriptions
     WHERE id_groupe = p_id_groupe AND statut = 'CONFIRMEE';
    IF v_nb < r_groupe.capacite THEN
      v_statut_insc := 'CONFIRMEE';
      p_statut      := 'CONFIRMEE';
    ELSE
      v_statut_insc := 'ATTENTE';
      p_statut      := 'EN_ATTENTE';
    END IF;
    INSERT INTO inscriptions (id_etudiant, id_groupe, date_demande, statut)
    VALUES (p_id_etudiant, p_id_groupe, v_demande, v_statut_insc);
    COMMIT;
  EXCEPTION
    WHEN e_deja_inscrit OR DUP_VAL_ON_INDEX THEN
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE_APPLICATION_ERROR(-20001, 'Etudiant deja inscrit a ce groupe.');
    WHEN e_meme_atelier THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20006, 'Deja inscrit a un autre groupe de ce meme atelier.');
    WHEN e_ferme THEN
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE_APPLICATION_ERROR(-20002, 'Les inscriptions sont fermees.');
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant ou groupe introuvable.');
    WHEN OTHERS THEN
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE;
  END inscrire_etudiant;

  -- Desistement : annulation + promotion du premier en attente = UNE transaction.
  PROCEDURE annuler_inscription(p_id_inscription IN NUMBER, p_id_etudiant IN NUMBER) IS
    r_insc     inscriptions%ROWTYPE;
    v_groupe   inscriptions.id_groupe%TYPE;
    v_proprio  inscriptions.id_etudiant%TYPE;
    v_verrou   groupes.id_groupe%TYPE;
  BEGIN
    SAVEPOINT sp_annuler;
    SELECT id_groupe, id_etudiant INTO v_groupe, v_proprio
      FROM inscriptions WHERE id_inscription = p_id_inscription;
    -- Controle du proprietaire AVANT de prendre un verrou
    IF p_id_etudiant IS NULL OR v_proprio <> p_id_etudiant THEN
      RAISE_APPLICATION_ERROR(-20006, 'Cette inscription ne vous appartient pas.');
    END IF;
    -- Meme ordre de verrouillage que inscrire_etudiant : groupe, puis inscription
    SELECT id_groupe INTO v_verrou FROM groupes WHERE id_groupe = v_groupe FOR UPDATE;
    SELECT * INTO r_insc FROM inscriptions WHERE id_inscription = p_id_inscription FOR UPDATE;
    IF r_insc.statut = 'ANNULEE' THEN
      RAISE_APPLICATION_ERROR(-20007, 'Inscription deja annulee.');
    END IF;
    UPDATE inscriptions SET statut = 'ANNULEE' WHERE id_inscription = p_id_inscription; -- RG10 : pas de DELETE
    IF r_insc.statut = 'CONFIRMEE' THEN
      -- une place vient de se liberer : le premier en attente la prend
      promouvoir_attente(v_groupe);
    END IF;
    COMMIT; -- annulation et promotion : une seule transaction
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO sp_annuler;
      RAISE_APPLICATION_ERROR(-20003, 'Inscription introuvable.');
    WHEN OTHERS THEN
      ROLLBACK TO sp_annuler;
      RAISE;
  END annuler_inscription;

  FUNCTION f_position_attente(p_id_inscription IN NUMBER) RETURN NUMBER IS
    v_pos NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_pos
      FROM inscriptions m
      JOIN inscriptions a ON a.id_groupe = m.id_groupe AND a.statut = 'ATTENTE'
     WHERE m.id_inscription = p_id_inscription AND m.statut = 'ATTENTE'
       AND (a.date_demande < m.date_demande
            OR (a.date_demande = m.date_demande AND a.id_inscription <= m.id_inscription));
    RETURN NULLIF(v_pos, 0);
  END f_position_attente;

  PROCEDURE consulter_ateliers IS
    CURSOR c_ateliers IS SELECT * FROM ateliers ORDER BY id_atelier;
    r_atelier c_ateliers%ROWTYPE;
  BEGIN
    OPEN c_ateliers;
    LOOP
      FETCH c_ateliers INTO r_atelier;
      EXIT WHEN c_ateliers%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(r_atelier.id_atelier || ' | ' || r_atelier.titre);
    END LOOP;
    CLOSE c_ateliers;
  END consulter_ateliers;

  PROCEDURE consulter_statut(p_id_etudiant IN NUMBER) IS
    CURSOR c_statut(p_e inscriptions.id_etudiant%TYPE) IS
      SELECT i.id_inscription, i.statut, a.titre, g.nom_groupe, g.date_atelier
        FROM inscriptions i
        JOIN groupes g  ON g.id_groupe = i.id_groupe
        JOIN ateliers a ON a.id_atelier = g.id_atelier
       WHERE i.id_etudiant = p_e
       ORDER BY g.date_atelier, i.id_inscription;
    r_ligne c_statut%ROWTYPE;
    v_nb    PLS_INTEGER := 0;
  BEGIN
    OPEN c_statut(p_id_etudiant);
    LOOP
      FETCH c_statut INTO r_ligne;
      EXIT WHEN c_statut%NOTFOUND;
      v_nb := v_nb + 1;
      DBMS_OUTPUT.PUT_LINE(r_ligne.titre || ' | ' || r_ligne.nom_groupe || ' | ' ||
        TO_CHAR(r_ligne.date_atelier, 'DD/MM/YYYY') || ' | ' || r_ligne.statut ||
        CASE WHEN r_ligne.statut = 'ATTENTE'
             THEN ' | position ' || f_position_attente(r_ligne.id_inscription) END);
    END LOOP;
    CLOSE c_statut;
    IF v_nb = 0 THEN
      DBMS_OUTPUT.PUT_LINE('Aucune inscription.');
    END IF;
  END consulter_statut;

END pkg_inscription;
/