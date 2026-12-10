CREATE OR REPLACE TRIGGER trg_notif_promotion
AFTER UPDATE OF statut ON inscriptions
FOR EACH ROW
WHEN (OLD.statut = 'ATTENTE' AND NEW.statut = 'CONFIRMEE')
DECLARE
  v_titre ateliers.titre%TYPE;
  v_nom   groupes.nom_groupe%TYPE;
BEGIN
  SELECT a.titre, g.nom_groupe INTO v_titre, v_nom
    FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE g.id_groupe = :NEW.id_groupe;
  INSERT INTO notifications (id_etudiant, message)
  VALUES (:NEW.id_etudiant, 'Place confirmee : ' || v_titre || ' - ' || v_nom);
END;
/
