CREATE OR REPLACE PACKAGE pkg_comptes AS
  PROCEDURE creer_compte(p_nom IN etudiants.nom%TYPE, p_prenom IN etudiants.prenom%TYPE,
                         p_email IN etudiants.email%TYPE, p_filiere IN etudiants.filiere%TYPE,
                         p_niveau IN etudiants.niveau%TYPE, p_mot_de_passe IN VARCHAR2);
  FUNCTION authentifier(p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN BOOLEAN;
  PROCEDURE changer_mot_de_passe(p_id_etudiant IN NUMBER, p_ancien IN VARCHAR2, p_nouveau IN VARCHAR2);
  PROCEDURE reinitialiser_mot_de_passe(p_id_etudiant IN NUMBER, p_nouveau IN VARCHAR2);
  PROCEDURE purger_comptes_inactifs(p_jours IN NUMBER);
END pkg_comptes;
/
CREATE OR REPLACE PACKAGE BODY pkg_comptes AS

  -- Calcule l'empreinte salee et iteree d'un mot de passe.
  FUNCTION hacher(p_sel IN VARCHAR2, p_mdp IN VARCHAR2) RETURN VARCHAR2 IS
    v_h RAW(32);
  BEGIN
    v_h := DBMS_CRYPTO.HASH(UTL_RAW.CAST_TO_RAW(p_sel || p_mdp), DBMS_CRYPTO.HASH_SH256);
    FOR i IN 1 .. 2000 LOOP
      v_h := DBMS_CRYPTO.HASH(UTL_RAW.CONCAT(v_h, UTL_RAW.CAST_TO_RAW(p_sel)), DBMS_CRYPTO.HASH_SH256);
    END LOOP;
    RETURN RAWTOHEX(v_h);
  END hacher;

  -- Refuse un mot de passe de moins de 8 caracteres.
  PROCEDURE verifier_mot_de_passe(p_mdp IN VARCHAR2) IS
  BEGIN
    IF p_mdp IS NULL OR LENGTH(p_mdp) < 8 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Le mot de passe doit contenir au moins 8 caracteres.');
    END IF;
  END verifier_mot_de_passe;

  -- Cree un compte etudiant avec un mot de passe hache.
  PROCEDURE creer_compte(p_nom IN etudiants.nom%TYPE, p_prenom IN etudiants.prenom%TYPE,
                         p_email IN etudiants.email%TYPE, p_filiere IN etudiants.filiere%TYPE,
                         p_niveau IN etudiants.niveau%TYPE, p_mot_de_passe IN VARCHAR2) IS
    v_sel etudiants.sel%TYPE := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));
  BEGIN
    IF TRIM(p_nom) IS NULL OR TRIM(p_prenom) IS NULL OR INSTR(p_email, '@') < 2
       OR TRIM(p_filiere) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20004, 'Nom, prenom, e-mail valide et filiere obligatoires.');
    END IF;
    IF p_niveau IS NULL OR p_niveau NOT IN ('L1','L2','L3','M1','M2','DOCTORAT') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Niveau invalide.');
    END IF;
    verifier_mot_de_passe(p_mot_de_passe);
    INSERT INTO etudiants (nom, prenom, email, filiere, niveau, mot_de_passe_hash, sel)
    VALUES (TRIM(p_nom), TRIM(p_prenom), LOWER(TRIM(p_email)), TRIM(p_filiere), p_niveau,
            hacher(v_sel, p_mot_de_passe), v_sel);
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Un compte existe deja pour cet e-mail.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END creer_compte;

  -- Fonction d'authentification d'APEX : etudiants actifs puis comptes APEX.
  FUNCTION authentifier(p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN BOOLEAN IS
    r_etu etudiants%ROWTYPE;
  BEGIN
    IF p_username IS NULL OR p_password IS NULL THEN
      RETURN FALSE;
    END IF;
    BEGIN
      SELECT * INTO r_etu FROM etudiants
       WHERE LOWER(email) = LOWER(TRIM(p_username))
         AND statut_compte = 'ACTIF' AND mot_de_passe_hash IS NOT NULL;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        BEGIN
          RETURN APEX_UTIL.IS_LOGIN_PASSWORD_VALID(p_username => p_username, p_password => p_password);
        EXCEPTION
          WHEN OTHERS THEN RETURN FALSE;
        END;
    END;
    RETURN hacher(r_etu.sel, p_password) = r_etu.mot_de_passe_hash;
  END authentifier;

  -- Change le mot de passe apres verification de l'ancien.
  PROCEDURE changer_mot_de_passe(p_id_etudiant IN NUMBER, p_ancien IN VARCHAR2, p_nouveau IN VARCHAR2) IS
    r_etu etudiants%ROWTYPE;
    v_sel etudiants.sel%TYPE := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));
  BEGIN
    verifier_mot_de_passe(p_nouveau);
    SELECT * INTO r_etu FROM etudiants WHERE id_etudiant = p_id_etudiant FOR UPDATE;
    IF r_etu.mot_de_passe_hash IS NULL OR hacher(r_etu.sel, p_ancien) <> r_etu.mot_de_passe_hash THEN
      RAISE_APPLICATION_ERROR(-20004, 'Ancien mot de passe incorrect.');
    END IF;
    UPDATE etudiants SET sel = v_sel, mot_de_passe_hash = hacher(v_sel, p_nouveau)
     WHERE id_etudiant = p_id_etudiant;
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant introuvable.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END changer_mot_de_passe;

  -- Definit un nouveau mot de passe pour un etudiant.
  PROCEDURE reinitialiser_mot_de_passe(p_id_etudiant IN NUMBER, p_nouveau IN VARCHAR2) IS
    v_sel etudiants.sel%TYPE := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));
  BEGIN
    verifier_mot_de_passe(p_nouveau);
    UPDATE etudiants SET sel = v_sel, mot_de_passe_hash = hacher(v_sel, p_nouveau)
     WHERE id_etudiant = p_id_etudiant;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant introuvable.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END reinitialiser_mot_de_passe;

  -- Supprime les comptes plus anciens que p_jours qui n'ont jamais eu d'inscription.
  PROCEDURE purger_comptes_inactifs(p_jours IN NUMBER) IS
    CURSOR c_inactifs(p_j NUMBER) IS
      SELECT e.id_etudiant FROM etudiants e
       WHERE e.date_creation_compte < SYSDATE - p_j
         AND NOT EXISTS (SELECT 1 FROM inscriptions i WHERE i.id_etudiant = e.id_etudiant);
    v_nb PLS_INTEGER := 0;
  BEGIN
    FOR r IN c_inactifs(p_jours) LOOP
      BEGIN
        pkg_gestion.supprimer_etudiant(r.id_etudiant);
        v_nb := v_nb + 1;
      EXCEPTION
        WHEN OTHERS THEN NULL;
      END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(v_nb || ' compte(s) inactif(s) supprime(s).');
  END purger_comptes_inactifs;

END pkg_comptes;
/
