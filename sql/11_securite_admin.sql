-- Execute avec ADMIN : cree les roles et deux comptes de demonstration.
SET DEFINE ON
ACCEPT mdp_etu  PROMPT 'Mot de passe etudiant_demo : '    HIDE
ACCEPT mdp_resp PROMPT 'Mot de passe responsable_demo : ' HIDE

CREATE ROLE role_etudiant;
CREATE ROLE role_responsable;

CREATE USER etudiant_demo    IDENTIFIED BY "&mdp_etu";
CREATE USER responsable_demo IDENTIFIED BY "&mdp_resp";
GRANT CREATE SESSION TO etudiant_demo, responsable_demo;

GRANT role_etudiant    TO etudiant_demo;
GRANT role_responsable TO responsable_demo;
