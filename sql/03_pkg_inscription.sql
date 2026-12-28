CREATE OR REPLACE PACKAGE BODY pkg_inscription AS

  -- Confirme les premiers etudiants en attente (date puis identifiant) tant qu'il reste des places, sans COMMIT.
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

  -- Inscrit un etudiant : verrouille le groupe et l'etudiant, controle les regles et renvoie CONFIRMEE ou EN_ATTENTE.
  PROCEDURE inscrire_etudiant(p_id_etudiant IN NUMBER, p_id_groupe IN NUMBER, p_statut OUT VARCHAR2) IS
    e_deja_inscrit EXCEPTION;
    e_ferme        EXCEPTION;
    e_meme_atelier EXCEPTION;
    e_profil_incomplet EXCEPTION;
    e_compte_inactif   EXCEPTION;
    r_etu          etudiants%ROWTYPE;
    r_groupe       groupes%ROWTYPE;
    v_id           etudiants.id_etudiant%TYPE;
    v_nb           PLS_INTEGER;
    v_statut_insc  inscriptions.statut%TYPE;

    v_demande      inscriptions.date_demande%TYPE := SYSTIMESTAMP;
  BEGIN
    SAVEPOINT sp_inscrire;
    p_statut := NULL;

    SELECT * INTO r_groupe FROM groupes WHERE id_groupe = p_id_groupe FOR UPDATE;

    SELECT * INTO r_etu FROM etudiants WHERE id_etudiant = p_id_etudiant FOR UPDATE;
    IF r_groupe.statut = 'FERME' THEN
      RAISE e_ferme;
    END IF;
    IF r_etu.statut_compte <> 'ACTIF' THEN
      RAISE e_compte_inactif;
    END IF;
    IF r_etu.filiere IS NULL OR r_etu.niveau IS NULL THEN
      RAISE e_profil_incomplet;
    END IF;
    SELECT COUNT(*) INTO v_nb FROM inscriptions
     WHERE id_etudiant = p_id_etudiant AND id_groupe = p_id_groupe AND statut <> 'ANNULEE';
    IF v_nb > 0 THEN
      RAISE e_deja_inscrit;
    END IF;

    SELECT COUNT(*) INTO v_nb
      FROM inscriptions i JOIN groupes g ON g.id_groupe = i.id_groupe
     WHERE i.id_etudiant = p_id_etudiant AND g.id_atelier = r_groupe.id_atelier
       AND i.id_groupe <> p_id_groupe AND i.statut <> 'ANNULEE';
    IF v_nb > 0 THEN
      RAISE e_meme_atelier;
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
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE_APPLICATION_ERROR(-20006, 'Deja inscrit a un autre groupe de ce meme atelier.');
    WHEN e_compte_inactif THEN
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE_APPLICATION_ERROR(-20010, 'Compte non actif : contactez le responsable.');
    WHEN e_profil_incomplet THEN
      ROLLBACK TO sp_inscrire; p_statut := NULL;
      RAISE_APPLICATION_ERROR(-20009, 'Profil incomplet : renseignez votre filiere et votre niveau.');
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

  -- Desistement : annule l'inscription et promeut le premier en attente dans une seule transaction.
  PROCEDURE annuler_inscription(p_id_inscription IN NUMBER, p_id_etudiant IN NUMBER) IS
    r_insc     inscriptions%ROWTYPE;
    v_groupe   inscriptions.id_groupe%TYPE;
    v_proprio  inscriptions.id_etudiant%TYPE;
    v_verrou   groupes.id_groupe%TYPE;
  BEGIN
    SAVEPOINT sp_annuler;
    SELECT id_groupe, id_etudiant INTO v_groupe, v_proprio
      FROM inscriptions WHERE id_inscription = p_id_inscription;

    IF p_id_etudiant IS NULL OR v_proprio <> p_id_etudiant THEN
      RAISE_APPLICATION_ERROR(-20004, 'Cette inscription ne vous appartient pas.');
    END IF;

    SELECT id_groupe INTO v_verrou FROM groupes WHERE id_groupe = v_groupe FOR UPDATE;
    SELECT * INTO r_insc FROM inscriptions WHERE id_inscription = p_id_inscription FOR UPDATE;
    IF r_insc.statut = 'ANNULEE' THEN
      RAISE_APPLICATION_ERROR(-20007, 'Inscription deja annulee.');
    END IF;
    UPDATE inscriptions SET statut = 'ANNULEE' WHERE id_inscription = p_id_inscription;
    IF r_insc.statut = 'CONFIRMEE' THEN

      promouvoir_attente(v_groupe);
    END IF;
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO sp_annuler;
      RAISE_APPLICATION_ERROR(-20003, 'Inscription introuvable.');
    WHEN OTHERS THEN
      ROLLBACK TO sp_annuler;
      RAISE;
  END annuler_inscription;

  -- Renvoie le rang d'une inscription dans la liste d'attente de son groupe (NULL si elle n'est pas en attente).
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

  -- Affiche la liste des ateliers.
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

  -- Affiche le statut et la position d'attente de chaque inscription d'un etudiant.
  PROCEDURE consulter_statut(p_id_etudiant IN NUMBER) IS
    CURSOR c_statut(p_e inscriptions.id_etudiant%TYPE) IS
      SELECT i.id_inscription, i.statut, a.titre, g.nom_groupe, g.date_atelier
        FROM inscriptions i
        JOIN groupes g  ON g.id_groupe = i.id_groupe
        JOIN ateliers a ON a.id_atelier = g.id_atelier
       WHERE i.id_etudiant = p_e
       ORDER BY g.date_atelier, i.id_inscription;
    r_ligne c_statut%ROWTYPE;
  BEGIN
    OPEN c_statut(p_id_etudiant);
    LOOP
      FETCH c_statut INTO r_ligne;
      EXIT WHEN c_statut%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(r_ligne.titre || ' | ' || r_ligne.nom_groupe || ' | ' ||
        TO_CHAR(r_ligne.date_atelier, 'DD/MM/YYYY') || ' | ' || r_ligne.statut ||
        CASE WHEN r_ligne.statut = 'ATTENTE'
             THEN ' | position ' || f_position_attente(r_ligne.id_inscription) END);
    END LOOP;
    CLOSE c_statut;
  END consulter_statut;

  -- Enregistre la filiere et le niveau d'un etudiant.
  PROCEDURE modifier_profil(p_id_etudiant IN etudiants.id_etudiant%TYPE, p_filiere IN etudiants.filiere%TYPE,
                            p_niveau IN etudiants.niveau%TYPE) IS
  BEGIN
    IF TRIM(p_filiere) IS NULL OR p_niveau IS NULL
       OR p_niveau NOT IN ('L1','L2','L3','M1','M2','DOCTORAT') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Filiere et niveau valides obligatoires.');
    END IF;
    UPDATE etudiants SET filiere = TRIM(p_filiere), niveau = p_niveau
     WHERE id_etudiant = p_id_etudiant;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant introuvable.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END modifier_profil;

  -- Renvoie 1 si la filiere et le niveau sont renseignes, sinon 0.
  FUNCTION f_profil_complet(p_id_etudiant IN NUMBER) RETURN NUMBER IS
    v_ok NUMBER;
  BEGIN
    SELECT CASE WHEN filiere IS NOT NULL AND niveau IS NOT NULL THEN 1 ELSE 0 END
      INTO v_ok FROM etudiants WHERE id_etudiant = p_id_etudiant;
    RETURN v_ok;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 0;
  END f_profil_complet;

  -- Renvoie le nombre de notifications non lues d'un etudiant.
  FUNCTION f_nb_notifications_non_lues(p_id_etudiant IN NUMBER) RETURN NUMBER IS
    v_nb NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_nb FROM notifications
     WHERE id_etudiant = p_id_etudiant AND lue = 'N';
    RETURN v_nb;
  END f_nb_notifications_non_lues;

  -- Marque une notification de l'etudiant comme lue.
  PROCEDURE marquer_notification_lue(p_id_etudiant IN NUMBER, p_id_notification IN NUMBER) IS
  BEGIN
    UPDATE notifications SET lue = 'O'
     WHERE id_notification = p_id_notification AND id_etudiant = p_id_etudiant;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END marquer_notification_lue;

  -- Marque toutes les notifications de l'etudiant comme lues.
  PROCEDURE marquer_notifications_lues(p_id_etudiant IN NUMBER) IS
  BEGIN
    UPDATE notifications SET lue = 'O' WHERE id_etudiant = p_id_etudiant AND lue = 'N';
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END marquer_notifications_lues;

END pkg_inscription;
/
