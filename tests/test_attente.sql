-- Reclassement de la liste d'attente apres un desistement
-- (Installer un systeme, Groupe 2 : 6 confirmes et 2 en attente apres le chargement des donnees)
-- ETAPE 1 : liste d'attente AVANT
SELECT e.prenom, i.statut, pkg_inscription.f_position_attente(i.id_inscription) AS position
  FROM inscriptions i
  JOIN etudiants e ON e.id_etudiant = i.id_etudiant
  JOIN groupes g ON g.id_groupe = i.id_groupe
  JOIN ateliers a ON a.id_atelier = g.id_atelier
 WHERE a.titre LIKE 'Installer%' AND g.nom_groupe = 'Groupe 2' AND i.statut = 'ATTENTE'
 ORDER BY position;

-- ETAPE 2 : un etudiant confirme se desiste
DECLARE
  v_i NUMBER; v_e NUMBER;
BEGIN
  SELECT i.id_inscription, i.id_etudiant INTO v_i, v_e
    FROM inscriptions i
    JOIN groupes g ON g.id_groupe = i.id_groupe
    JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE a.titre LIKE 'Installer%' AND g.nom_groupe = 'Groupe 2' AND i.statut = 'CONFIRMEE'
   ORDER BY i.id_inscription FETCH FIRST 1 ROW ONLY;
  pkg_inscription.annuler_inscription(v_i, v_e);
END;
/

-- ETAPE 3 : APRES. Le 1er en attente est CONFIRMEE, le 2e passe a la position 1
SELECT e.prenom, i.statut, pkg_inscription.f_position_attente(i.id_inscription) AS position
  FROM inscriptions i
  JOIN etudiants e ON e.id_etudiant = i.id_etudiant
  JOIN groupes g ON g.id_groupe = i.id_groupe
  JOIN ateliers a ON a.id_atelier = g.id_atelier
 WHERE a.titre LIKE 'Installer%' AND g.nom_groupe = 'Groupe 2' AND i.statut IN ('ATTENTE','ANNULEE')
 ORDER BY i.statut, position;
