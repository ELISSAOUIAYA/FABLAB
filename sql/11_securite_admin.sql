-- A executer avec l'utilisateur ADMIN (Database Actions ou SQL Developer, connexion ADMIN).
-- Cree les roles et deux comptes de demonstration. Les mots de passe sont demandes, jamais ecrits ici.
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
-- Ensuite : executer 11_securite_fablab.sql avec l'utilisateur FABLAB.
