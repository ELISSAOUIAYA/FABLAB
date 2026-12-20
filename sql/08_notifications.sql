-- Remplace l'ancien trigger limite aux promotions
BEGIN
  EXECUTE IMMEDIATE 'DROP TRIGGER trg_notif_promotion';
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/
CREATE OR REPLACE TRIGGER trg_notif_inscription
AFTER INSERT OR UPDATE OF statut ON inscriptions
FOR EACH ROW
DECLARE
  v_info    VARCHAR2(300);
  v_message notifications.message%TYPE;
BEGIN
  IF UPDATING AND :OLD.statut = :NEW.statut THEN
    RETURN;
  END IF;
  SELECT a.titre || ' - ' || g.nom_groupe || ' (' || TO_CHAR(g.date_atelier, 'DD/MM/YYYY HH24:MI') || ')'
    INTO v_info
    FROM groupes g JOIN ateliers a ON a.id_atelier = g.id_atelier
   WHERE g.id_groupe = :NEW.id_groupe;
  IF INSERTING THEN
    v_message := CASE WHEN :NEW.statut = 'CONFIRMEE'
                      THEN 'Inscription confirmee : '
                      ELSE 'Inscription en liste d''attente : ' END || v_info;
  ELSIF :NEW.statut = 'ANNULEE' THEN
    v_message := 'Desistement enregistre : ' || v_info;
  ELSIF :OLD.statut = 'ATTENTE' AND :NEW.statut = 'CONFIRMEE' THEN
    v_message := 'Place liberee, inscription confirmee : ' || v_info;
  ELSE
    RETURN;
  END IF;
  INSERT INTO notifications (id_etudiant, message) VALUES (:NEW.id_etudiant, v_message);
END;
/
