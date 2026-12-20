-- Tests de la partie statistiques / notifications / tableau de bord (Personne 4).

SET SERVEROUTPUT ON

-- ===== A. Requetes utilisees par le tableau de bord (page 20) =====
-- A1. Chiffres cles (cartes) : une ligne par indicateur
SELECT 1 AS ordre, 'Inscrits' AS libelle, SUM(confirmes) AS valeur FROM v_stats_groupes
UNION ALL SELECT 2, 'En attente', SUM(en_attente) FROM v_stats_groupes
UNION ALL SELECT 3, 'Desistements', SUM(desistements) FROM v_stats_groupes
UNION ALL SELECT 4, 'Capacite totale', SUM(capacite) FROM v_stats_groupes
UNION ALL SELECT 5, 'Places libres', SUM(places_disponibles) FROM v_stats_groupes
UNION ALL SELECT 6, 'Taux de remplissage',
       ROUND(100 * SUM(confirmes) / NULLIF(SUM(capacite), 0), 1) FROM v_stats_groupes
ORDER BY ordre;

-- A2. Repartition des inscriptions (graphique en anneau)
SELECT statut AS libelle, COUNT(*) AS nb
  FROM inscriptions
 GROUP BY statut
 ORDER BY nb DESC;

-- A3. Ateliers les plus demandes (graphique en barres, top 5)
SELECT titre, SUM(confirmes + en_attente + desistements) AS nb_demandes
  FROM v_stats_groupes
 GROUP BY id_atelier, titre
 ORDER BY nb_demandes DESC
 FETCH FIRST 5 ROWS ONLY;

-- A4. Taux de presence par atelier (NULL = pas encore de pointage)
SELECT a.titre, pkg_stats.f_taux_presence(a.id_atelier) AS taux_presence
  FROM ateliers a
 ORDER BY a.id_atelier;

-- A5. Dernieres notifications
SELECT e.prenom AS etudiant, n.message,
       TO_CHAR(n.date_creation, 'DD/MM/YYYY HH24:MI') AS date_notif,
       CASE n.lue WHEN 'O' THEN 'Lue' ELSE 'Nouvelle' END AS statut
  FROM notifications n
  JOIN etudiants e ON e.id_etudiant = n.id_etudiant
 ORDER BY n.date_creation DESC, n.id_notification DESC
 FETCH FIRST 10 ROWS ONLY;

-- ===== B. Coherence des chiffres (attendu : OK partout) =====
DECLARE
  v_a NUMBER;
  v_b NUMBER;
BEGIN
  -- B1. La fonction egale le calcul de la carte "Taux de remplissage"
  SELECT ROUND(100 * SUM(confirmes) / NULLIF(SUM(capacite), 0), 1) INTO v_b FROM v_stats_groupes;
  v_a := f_taux_remplissage_global;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_a = v_b THEN 'OK' ELSE 'ECHEC' END
    || ' (taux global) : fonction ' || v_a || ' / vue ' || v_b);

  -- B2. Inscrits (carte) = nombre de lignes CONFIRMEE
  SELECT SUM(confirmes) INTO v_a FROM v_stats_groupes;
  SELECT COUNT(*) INTO v_b FROM inscriptions WHERE statut = 'CONFIRMEE';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_a = v_b THEN 'OK' ELSE 'ECHEC' END
    || ' (inscrits) : vue ' || v_a || ' / table ' || v_b);

  -- B3. Places libres = capacite totale - confirmes
  SELECT SUM(places_disponibles) INTO v_a FROM v_stats_groupes;
  SELECT SUM(capacite) - SUM(confirmes) INTO v_b FROM v_stats_groupes;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_a = v_b THEN 'OK' ELSE 'ECHEC' END
    || ' (places libres) : ' || v_a || ' / ' || v_b);

  -- B4. L'anneau couvre toutes les inscriptions (confirmees + attente + annulees)
  SELECT SUM(confirmes + en_attente + desistements) INTO v_a FROM v_stats_groupes;
  SELECT COUNT(*) INTO v_b FROM inscriptions;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_a = v_b THEN 'OK' ELSE 'ECHEC' END
    || ' (total inscriptions) : vue ' || v_a || ' / table ' || v_b);
END;
/

-- B5. Procedure de lecture : liste des groupes avec places libres
BEGIN
  p_liste_places_libres;
END;
/