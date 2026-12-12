-- Journal des changements de statut (INSCRIPTION / DESISTEMENT / PROMOTION)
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
-- RG10 : une inscription n'est jamais supprimee (code propre : -20008)
CREATE OR REPLACE TRIGGER trg_insc_no_delete
BEFORE DELETE ON inscriptions
BEGIN
  RAISE_APPLICATION_ERROR(-20008, 'Suppression interdite : annulez l''inscription.');
END;
/
