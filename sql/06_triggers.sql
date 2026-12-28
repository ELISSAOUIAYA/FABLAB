-- Journalise chaque inscription et chaque changement de statut.
CREATE OR REPLACE TRIGGER trg_insc_historique
AFTER INSERT OR UPDATE OF statut ON inscriptions
FOR EACH ROW
DECLARE
  v_operation historique_inscriptions.operation%TYPE;
BEGIN
  IF INSERTING THEN
    v_operation := 'INSCRIPTION';
  ELSIF :OLD.statut = :NEW.statut THEN
    RETURN;
  ELSIF :NEW.statut = 'ANNULEE' THEN
    v_operation := 'DESISTEMENT';
  ELSIF :OLD.statut = 'ATTENTE' AND :NEW.statut = 'CONFIRMEE' THEN
    v_operation := 'PROMOTION';
  ELSE
    v_operation := 'MODIFICATION';
  END IF;
  INSERT INTO historique_inscriptions (id_inscription, ancien_statut, nouveau_statut, operation)
  VALUES (:NEW.id_inscription, :OLD.statut, :NEW.statut, v_operation);
END;
/

-- Interdit la suppression d'une inscription (RG10).
CREATE OR REPLACE TRIGGER trg_insc_no_delete
BEFORE DELETE ON inscriptions
BEGIN
  RAISE_APPLICATION_ERROR(-20008, 'Suppression interdite : annulez l''inscription.');
END;
/

-- Cree une notification a chaque inscription, mise en attente, desistement et promotion.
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
