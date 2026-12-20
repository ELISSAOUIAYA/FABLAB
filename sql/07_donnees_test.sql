-- ATTENTION : efface puis recharge toutes les donnees (fictives).
SET DEFINE OFF
ALTER TRIGGER trg_insc_no_delete DISABLE;
DELETE FROM notifications;
DELETE FROM presences;
DELETE FROM historique_inscriptions;
DELETE FROM inscriptions;
DELETE FROM groupes;
DELETE FROM ateliers;
DELETE FROM etudiants;
COMMIT;
ALTER TRIGGER trg_insc_no_delete ENABLE;
DECLARE
  TYPE t_texte IS TABLE OF VARCHAR2(150);
  TYPE t_ids IS TABLE OF NUMBER;
  v_prenoms t_texte := t_texte('Amine','Sara','Youssef','Imane','Omar','Salma','Hamza','Nada','Mehdi','Aya',
    'Anas','Hiba','Reda','Khadija','Ilyas','Meryem','Ayoub','Fatima','Zakaria','Chaimae',
    'Walid','Hajar','Karim','Doha','Samir','Ikram','Nabil','Rim','Taha','Lina');
  v_titres t_texte := t_texte('Anatomie d''un ordinateur','Démonter et remonter un ordinateur',
    'Installer un système d''exploitation','Diagnostic et maintenance d''un PC',
    'Initiation à l''impression 3D','Architecture et objets connectés','Raspberry PI et systèmes embarqués');
  -- Nombre de demandes par groupe (3 groupes par atelier)
  v_demandes t_ids := t_ids(0,5,4, 0,7,5, 9,8,6, 4,3,2, 8,7,5, 3,2,1, 6,5,4);
  v_etu    t_ids := t_ids();
  v_grp    t_ids := t_ids();
  v_id     NUMBER;
  v_atel   NUMBER;
  v_pos    PLS_INTEGER;
  v_rang   PLS_INTEGER;
  v_statut VARCHAR2(10);
  PROCEDURE annuler(p_rang_groupe PLS_INTEGER, p_statut VARCHAR2) IS
    v_insc inscriptions.id_inscription%TYPE;
    v_e    inscriptions.id_etudiant%TYPE;
  BEGIN
    SELECT id_inscription, id_etudiant INTO v_insc, v_e FROM inscriptions
     WHERE id_groupe = v_grp(p_rang_groupe) AND statut = p_statut
     ORDER BY date_demande, id_inscription FETCH FIRST 1 ROW ONLY;
    pkg_inscription.annuler_inscription(v_insc, v_e);
  END;
BEGIN
  FOR i IN 1..v_prenoms.COUNT LOOP
    INSERT INTO etudiants (nom, prenom, email, filiere, niveau)
    VALUES ('Test', v_prenoms(i), LOWER(v_prenoms(i)) || '@example.com',
            CASE MOD(i, 3) WHEN 0 THEN 'Informatique' WHEN 1 THEN 'DevOps' ELSE 'Mathematiques' END,
            CASE MOD(i, 4) WHEN 0 THEN 'L3' WHEN 1 THEN 'M1' WHEN 2 THEN 'M2' ELSE 'L2' END)
    RETURNING id_etudiant INTO v_id;
    v_etu.EXTEND; v_etu(v_etu.COUNT) := v_id;
  END LOOP;
  FOR a IN 1..v_titres.COUNT LOOP
    INSERT INTO ateliers (titre, date_atelier) VALUES (v_titres(a), DATE '2026-12-05' + 7 * (a - 1))
    RETURNING id_atelier INTO v_atel;
    FOR g IN 1..3 LOOP
      INSERT INTO groupes (id_atelier, nom_groupe, date_atelier, capacite)
      VALUES (v_atel, 'Groupe ' || g, DATE '2026-12-05' + 7 * (a - 1),
              CASE WHEN a = 1 AND g = 1 THEN 2 WHEN a = 2 AND g = 1 THEN 1 ELSE 6 END)
      RETURNING id_groupe INTO v_id;
      v_grp.EXTEND; v_grp(v_grp.COUNT) := v_id;
    END LOOP;
  END LOOP;
  COMMIT;
  -- Atelier 1, Groupe 1 : Amine, Sara confirmes ; Youssef en attente
  FOR i IN 1..3 LOOP
    pkg_inscription.inscrire_etudiant(v_etu(i), v_grp(1), v_statut);
  END LOOP;
  FOR a IN 1..7 LOOP
    v_pos := CASE WHEN a = 1 THEN 6 ELSE 1 END;
    FOR g IN 1..3 LOOP
      v_rang := (a - 1) * 3 + g;
      FOR n IN 1..v_demandes(v_rang) LOOP
        pkg_inscription.inscrire_etudiant(v_etu(v_pos), v_grp(v_rang), v_statut);
        v_pos := v_pos + 1;
      END LOOP;
    END LOOP;
  END LOOP;
  -- Desistements (les promotions sont automatiques)
  annuler(7, 'CONFIRMEE');
  annuler(7, 'CONFIRMEE');
  annuler(13, 'CONFIRMEE');
  annuler(19, 'CONFIRMEE');
  annuler(5, 'ATTENTE');
  -- Presences de l'atelier 1 (deja passe)
  v_pos := 0;
  FOR r IN (SELECT id_inscription FROM inscriptions
             WHERE statut = 'CONFIRMEE' AND id_groupe IN (v_grp(1), v_grp(2), v_grp(3))
             ORDER BY id_inscription) LOOP
    v_pos := v_pos + 1;
    pkg_stats.pointer_presence(r.id_inscription, CASE WHEN MOD(v_pos, 4) = 0 THEN 'N' ELSE 'O' END);
  END LOOP;
  UPDATE groupes SET statut = 'FERME' WHERE id_groupe IN (v_grp(2), v_grp(3));
  COMMIT;
END;
/
SELECT (SELECT COUNT(*) FROM etudiants) AS etudiants,
       (SELECT COUNT(*) FROM ateliers) AS ateliers,
       (SELECT COUNT(*) FROM groupes) AS groupes,
       (SELECT COUNT(*) FROM inscriptions) AS inscriptions,
       (SELECT COUNT(*) FROM historique_inscriptions) AS historique,
       (SELECT COUNT(*) FROM notifications) AS notifications
  FROM dual;
