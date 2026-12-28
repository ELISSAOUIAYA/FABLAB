-- Tache planifiee quotidienne : supprime les comptes sans inscription depuis 90 jours.
BEGIN
  DBMS_SCHEDULER.DROP_JOB('JOB_PURGE_COMPTES', TRUE);
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'JOB_PURGE_COMPTES',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'BEGIN pkg_comptes.purger_comptes_inactifs(90); END;',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=DAILY;BYHOUR=3;BYMINUTE=0;BYSECOND=0',
    enabled         => TRUE,
    comments        => 'Supprime les comptes sans inscription depuis 90 jours');
END;
/
SELECT job_name, enabled, TO_CHAR(next_run_date, 'DD/MM/YYYY HH24:MI') AS prochaine_execution
  FROM user_scheduler_jobs WHERE job_name = 'JOB_PURGE_COMPTES';
