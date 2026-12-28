-- Statistiques par groupe : effectifs, places disponibles et taux de remplissage.
CREATE OR REPLACE VIEW v_stats_groupes AS
SELECT g.id_groupe, g.id_atelier, a.titre, g.nom_groupe, g.capacite,
       COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) AS confirmes,
       COUNT(CASE WHEN i.statut = 'ATTENTE'   THEN 1 END) AS en_attente,
       COUNT(CASE WHEN i.statut = 'ANNULEE'   THEN 1 END) AS desistements,
       g.capacite - COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) AS places_disponibles,
       ROUND(100 * COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) / g.capacite, 1) AS taux
  FROM groupes g
  JOIN ateliers a ON a.id_atelier = g.id_atelier
  LEFT JOIN inscriptions i ON i.id_groupe = g.id_groupe
 GROUP BY g.id_groupe, g.id_atelier, a.titre, g.nom_groupe, g.capacite;

CREATE OR REPLACE PACKAGE BODY pkg_gestion AS

  -- Ajoute un atelier et renvoie son identifiant.
  PROCEDURE ajouter_atelier(p_titre IN ateliers.titre%TYPE, p_id_atelier OUT ateliers.id_atelier%TYPE) IS
  BEGIN
    INSERT INTO ateliers (titre) VALUES (TRIM(p_titre)) RETURNING id_atelier INTO p_id_atelier;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Un atelier porte deja ce titre.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END ajouter_atelier;

  -- Modifie le titre d'un atelier.
  PROCEDURE modifier_atelier(p_id_atelier IN ateliers.id_atelier%TYPE, p_titre IN ateliers.titre%TYPE) IS
  BEGIN
    UPDATE ateliers SET titre = TRIM(p_titre) WHERE id_atelier = p_id_atelier;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Atelier introuvable.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Un atelier porte deja ce titre.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END modifier_atelier;

  -- Supprime un atelier et ses groupes s'il n'a aucune inscription.
  PROCEDURE supprimer_atelier(p_id_atelier IN ateliers.id_atelier%TYPE) IS
    CURSOR c_groupes(p_id ateliers.id_atelier%TYPE) IS
      SELECT id_groupe FROM groupes WHERE id_atelier = p_id FOR UPDATE;
    v_id_groupe groupes.id_groupe%TYPE;
    v_id        ateliers.id_atelier%TYPE;
    v_nb        PLS_INTEGER;
  BEGIN
    SELECT id_atelier INTO v_id FROM ateliers WHERE id_atelier = p_id_atelier FOR UPDATE;
    OPEN c_groupes(p_id_atelier);
    LOOP
      FETCH c_groupes INTO v_id_groupe;
      EXIT WHEN c_groupes%NOTFOUND;
      SELECT COUNT(*) INTO v_nb FROM inscriptions WHERE id_groupe = v_id_groupe;
      IF v_nb > 0 THEN
        RAISE_APPLICATION_ERROR(-20004, 'Suppression refusee : des inscriptions existent.');
      END IF;
    END LOOP;
    CLOSE c_groupes;
    DELETE FROM groupes  WHERE id_atelier = p_id_atelier;
    DELETE FROM ateliers WHERE id_atelier = p_id_atelier;
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20003, 'Atelier introuvable.');
    WHEN OTHERS THEN
      IF c_groupes%ISOPEN THEN CLOSE c_groupes; END IF;
      ROLLBACK;
      RAISE;
  END supprimer_atelier;

  -- Cree un groupe pour un atelier avec sa date et sa capacite.
  PROCEDURE creer_groupe(p_id_atelier IN groupes.id_atelier%TYPE, p_nom IN groupes.nom_groupe%TYPE,
                         p_date IN groupes.date_atelier%TYPE, p_capacite IN groupes.capacite%TYPE,
                         p_id_groupe OUT groupes.id_groupe%TYPE) IS
    v_id ateliers.id_atelier%TYPE;
  BEGIN
    IF p_capacite IS NULL OR p_capacite <= 0 THEN
      RAISE_APPLICATION_ERROR(-20005, 'La capacite doit etre positive.');
    END IF;
    SELECT id_atelier INTO v_id FROM ateliers WHERE id_atelier = p_id_atelier FOR UPDATE;
    INSERT INTO groupes (id_atelier, nom_groupe, date_atelier, capacite)
    VALUES (p_id_atelier, TRIM(p_nom), p_date, p_capacite)
    RETURNING id_groupe INTO p_id_groupe;
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20003, 'Atelier introuvable.');
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Ce nom de groupe existe deja pour cet atelier.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END creer_groupe;

  -- Change la capacite d'un groupe sans passer sous le nombre de confirmes et promeut l'attente si elle augmente.
  PROCEDURE modifier_capacite(p_id_groupe IN groupes.id_groupe%TYPE, p_capacite IN groupes.capacite%TYPE) IS
    e_capacite_invalide EXCEPTION;
    r_groupe groupes%ROWTYPE;
    v_nb     PLS_INTEGER;
  BEGIN
    SELECT * INTO r_groupe FROM groupes WHERE id_groupe = p_id_groupe FOR UPDATE;
    SELECT COUNT(*) INTO v_nb FROM inscriptions
     WHERE id_groupe = p_id_groupe AND statut = 'CONFIRMEE';
    IF p_capacite IS NULL OR p_capacite <= 0 OR p_capacite < v_nb THEN
      RAISE e_capacite_invalide;
    END IF;
    UPDATE groupes SET capacite = p_capacite WHERE id_groupe = p_id_groupe;
    IF p_capacite > r_groupe.capacite THEN
      pkg_inscription.promouvoir_attente(p_id_groupe);
    END IF;
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20003, 'Groupe introuvable.');
    WHEN e_capacite_invalide THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20005, 'Capacite invalide (inferieure aux confirmes ou nulle).');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END modifier_capacite;

  -- Ouvre ou ferme un groupe.
  PROCEDURE changer_statut_groupe(p_id_groupe IN groupes.id_groupe%TYPE, p_statut IN groupes.statut%TYPE) IS
  BEGIN
    IF p_statut IS NULL OR p_statut NOT IN ('OUVERT','FERME') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Statut invalide.');
    END IF;
    UPDATE groupes SET statut = p_statut WHERE id_groupe = p_id_groupe;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Groupe introuvable.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END changer_statut_groupe;

  -- Ferme tous les groupes d'un atelier (cloture des inscriptions).
  PROCEDURE cloturer_atelier(p_id_atelier IN ateliers.id_atelier%TYPE) IS
  BEGIN
    UPDATE groupes SET statut = 'FERME' WHERE id_atelier = p_id_atelier;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Aucun groupe pour cet atelier.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END cloturer_atelier;

  -- Cree la fiche d'un etudiant.
  PROCEDURE ajouter_etudiant(p_nom IN etudiants.nom%TYPE, p_prenom IN etudiants.prenom%TYPE,
                             p_email IN etudiants.email%TYPE, p_filiere IN etudiants.filiere%TYPE,
                             p_niveau IN etudiants.niveau%TYPE, p_id_etudiant OUT etudiants.id_etudiant%TYPE) IS
  BEGIN
    IF TRIM(p_nom) IS NULL OR TRIM(p_prenom) IS NULL OR INSTR(p_email, '@') < 2 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Nom, prenom et e-mail valide obligatoires.');
    END IF;
    IF p_niveau IS NOT NULL AND p_niveau NOT IN ('L1','L2','L3','M1','M2','DOCTORAT') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Niveau invalide.');
    END IF;
    INSERT INTO etudiants (nom, prenom, email, filiere, niveau)
    VALUES (TRIM(p_nom), TRIM(p_prenom), LOWER(TRIM(p_email)), TRIM(p_filiere), p_niveau)
    RETURNING id_etudiant INTO p_id_etudiant;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Cet e-mail existe deja.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END ajouter_etudiant;

  -- Modifie la fiche d'un etudiant.
  PROCEDURE modifier_etudiant(p_id_etudiant IN etudiants.id_etudiant%TYPE, p_nom IN etudiants.nom%TYPE,
                              p_prenom IN etudiants.prenom%TYPE, p_email IN etudiants.email%TYPE,
                              p_filiere IN etudiants.filiere%TYPE, p_niveau IN etudiants.niveau%TYPE) IS
  BEGIN
    IF TRIM(p_nom) IS NULL OR TRIM(p_prenom) IS NULL OR INSTR(p_email, '@') < 2 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Nom, prenom et e-mail valide obligatoires.');
    END IF;
    IF p_niveau IS NOT NULL AND p_niveau NOT IN ('L1','L2','L3','M1','M2','DOCTORAT') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Niveau invalide.');
    END IF;
    UPDATE etudiants
       SET nom = TRIM(p_nom), prenom = TRIM(p_prenom), email = LOWER(TRIM(p_email)),
           filiere = TRIM(p_filiere), niveau = p_niveau
     WHERE id_etudiant = p_id_etudiant;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant introuvable.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Cet e-mail existe deja.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END modifier_etudiant;

  -- Supprime un etudiant qui n'a jamais eu d'inscription.
  PROCEDURE supprimer_etudiant(p_id_etudiant IN etudiants.id_etudiant%TYPE) IS
    v_id etudiants.id_etudiant%TYPE;
    v_nb PLS_INTEGER;
  BEGIN
    SELECT id_etudiant INTO v_id FROM etudiants WHERE id_etudiant = p_id_etudiant FOR UPDATE;
    SELECT COUNT(*) INTO v_nb FROM inscriptions WHERE id_etudiant = p_id_etudiant;
    IF v_nb > 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Suppression refusee : l''etudiant a des inscriptions.');
    END IF;
    DELETE FROM notifications WHERE id_etudiant = p_id_etudiant;
    DELETE FROM etudiants WHERE id_etudiant = p_id_etudiant;
    COMMIT;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant introuvable.');
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END supprimer_etudiant;

  -- Active ou desactive un compte ; la desactivation annule les inscriptions de l'etudiant.
  PROCEDURE changer_statut_compte(p_id_etudiant IN etudiants.id_etudiant%TYPE,
                                  p_statut IN etudiants.statut_compte%TYPE) IS
    CURSOR c_insc(p_e inscriptions.id_etudiant%TYPE) IS
      SELECT id_inscription FROM inscriptions
       WHERE id_etudiant = p_e AND statut <> 'ANNULEE'
       ORDER BY id_inscription;
  BEGIN
    IF p_statut IS NULL OR p_statut NOT IN ('ACTIF','DESACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Statut de compte invalide.');
    END IF;
    UPDATE etudiants SET statut_compte = p_statut WHERE id_etudiant = p_id_etudiant;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Etudiant introuvable.');
    END IF;
    COMMIT;
    IF p_statut = 'DESACTIVE' THEN

      FOR r IN c_insc(p_id_etudiant) LOOP
        pkg_inscription.annuler_inscription(r.id_inscription, p_id_etudiant);
      END LOOP;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
  END changer_statut_compte;

  -- Permet au responsable de retirer un etudiant d'un groupe, avec promotion du suivant.
  PROCEDURE annuler_inscription_responsable(p_id_inscription IN NUMBER) IS
    v_etudiant inscriptions.id_etudiant%TYPE;
  BEGIN
    SELECT id_etudiant INTO v_etudiant FROM inscriptions WHERE id_inscription = p_id_inscription;
    pkg_inscription.annuler_inscription(p_id_inscription, v_etudiant);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'Inscription introuvable.');
  END annuler_inscription_responsable;

  -- Affiche les groupes d'un atelier.
  PROCEDURE afficher_groupes(p_id_atelier IN ateliers.id_atelier%TYPE) IS
    CURSOR c_groupes(p_id ateliers.id_atelier%TYPE) IS
      SELECT * FROM groupes WHERE id_atelier = p_id ORDER BY nom_groupe;
    r_groupe c_groupes%ROWTYPE;
  BEGIN
    OPEN c_groupes(p_id_atelier);
    LOOP
      FETCH c_groupes INTO r_groupe;
      EXIT WHEN c_groupes%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(r_groupe.id_groupe || ' | ' || r_groupe.nom_groupe || ' | ' ||
        TO_CHAR(r_groupe.date_atelier, 'DD/MM/YYYY') || ' | ' || r_groupe.capacite || ' | ' || r_groupe.statut);
    END LOOP;
    CLOSE c_groupes;
  END afficher_groupes;

  -- Renvoie le nombre de places libres d'un groupe.
  FUNCTION f_places_disponibles(p_id_groupe IN groupes.id_groupe%TYPE) RETURN NUMBER IS
    v_places NUMBER;
  BEGIN
    SELECT places_disponibles INTO v_places FROM v_stats_groupes WHERE id_groupe = p_id_groupe;
    RETURN v_places;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'Groupe introuvable.');
  END f_places_disponibles;

  -- Affiche les etudiants d'un groupe pour un statut donne, dans l'ordre de demande.
  PROCEDURE afficher_par_statut(p_id_groupe IN groupes.id_groupe%TYPE,
                                p_statut    IN inscriptions.statut%TYPE) IS
    CURSOR c_liste(p_g inscriptions.id_groupe%TYPE, p_s inscriptions.statut%TYPE) IS
      SELECT e.nom, e.prenom, e.email, i.date_demande
        FROM inscriptions i JOIN etudiants e ON e.id_etudiant = i.id_etudiant
       WHERE i.id_groupe = p_g AND i.statut = p_s
       ORDER BY i.date_demande, i.id_inscription;
    r_ligne  c_liste%ROWTYPE;
    v_places NUMBER;
    v_rang   PLS_INTEGER := 0;
  BEGIN
    v_places := f_places_disponibles(p_id_groupe);
    OPEN c_liste(p_id_groupe, p_statut);
    LOOP
      FETCH c_liste INTO r_ligne;
      EXIT WHEN c_liste%NOTFOUND;
      v_rang := v_rang + 1;
      DBMS_OUTPUT.PUT_LINE(v_rang || '. ' || r_ligne.nom || ' ' || r_ligne.prenom || ' | ' ||
        r_ligne.email || ' | ' || TO_CHAR(r_ligne.date_demande, 'DD/MM/YYYY HH24:MI:SS'));
    END LOOP;
    CLOSE c_liste;
    IF v_rang = 0 THEN
      DBMS_OUTPUT.PUT_LINE('Aucun etudiant.');
    END IF;
  END afficher_par_statut;

  -- Affiche les etudiants confirmes d'un groupe.
  PROCEDURE afficher_inscrits(p_id_groupe IN groupes.id_groupe%TYPE) IS
  BEGIN
    afficher_par_statut(p_id_groupe, 'CONFIRMEE');
  END afficher_inscrits;

  -- Affiche la liste d'attente ordonnee d'un groupe.
  PROCEDURE afficher_attente(p_id_groupe IN groupes.id_groupe%TYPE) IS
  BEGIN
    afficher_par_statut(p_id_groupe, 'ATTENTE');
  END afficher_attente;

  -- Affiche les etudiants desistes d'un groupe.
  PROCEDURE afficher_desistes(p_id_groupe IN groupes.id_groupe%TYPE) IS
  BEGIN
    afficher_par_statut(p_id_groupe, 'ANNULEE');
  END afficher_desistes;

  -- Affiche les effectifs, les places et le taux de remplissage de chaque groupe.
  PROCEDURE afficher_statistiques IS
    CURSOR c_stats IS SELECT * FROM v_stats_groupes ORDER BY id_atelier, nom_groupe;
    r_stat c_stats%ROWTYPE;
  BEGIN
    OPEN c_stats;
    LOOP
      FETCH c_stats INTO r_stat;
      EXIT WHEN c_stats%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(r_stat.titre || ' | ' || r_stat.nom_groupe ||
        ' | confirmes ' || r_stat.confirmes || '/' || r_stat.capacite ||
        ' | attente ' || r_stat.en_attente || ' | desistes ' || r_stat.desistements ||
        ' | places ' || r_stat.places_disponibles || ' | taux ' || r_stat.taux || '%');
    END LOOP;
    CLOSE c_stats;
  END afficher_statistiques;

  -- Affiche les ateliers classes par nombre de demandes.
  PROCEDURE afficher_ateliers_demandes IS
    CURSOR c_top IS
      SELECT titre, SUM(confirmes + en_attente + desistements) AS demandes
        FROM v_stats_groupes
       GROUP BY id_atelier, titre
       ORDER BY demandes DESC, titre;
    r_top c_top%ROWTYPE;
  BEGIN
    OPEN c_top;
    LOOP
      FETCH c_top INTO r_top;
      EXIT WHEN c_top%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(r_top.titre || ' : ' || r_top.demandes || ' demande(s)');
    END LOOP;
    CLOSE c_top;
  END afficher_ateliers_demandes;

END pkg_gestion;
/
