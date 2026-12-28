CREATE OR REPLACE PACKAGE pkg_inscription AS
  PROCEDURE inscrire_etudiant(p_id_etudiant IN NUMBER, p_id_groupe IN NUMBER, p_statut OUT VARCHAR2);
  PROCEDURE annuler_inscription(p_id_inscription IN NUMBER, p_id_etudiant IN NUMBER);
  PROCEDURE promouvoir_attente(p_id_groupe IN NUMBER);
  FUNCTION f_position_attente(p_id_inscription IN NUMBER) RETURN NUMBER;
  PROCEDURE modifier_profil(p_id_etudiant IN etudiants.id_etudiant%TYPE, p_filiere IN etudiants.filiere%TYPE,
                            p_niveau IN etudiants.niveau%TYPE);
  FUNCTION f_profil_complet(p_id_etudiant IN NUMBER) RETURN NUMBER;
  FUNCTION f_nb_notifications_non_lues(p_id_etudiant IN NUMBER) RETURN NUMBER;
  PROCEDURE marquer_notification_lue(p_id_etudiant IN NUMBER, p_id_notification IN NUMBER);
  PROCEDURE marquer_notifications_lues(p_id_etudiant IN NUMBER);
  PROCEDURE consulter_ateliers;
  PROCEDURE consulter_statut(p_id_etudiant IN NUMBER);
END pkg_inscription;
/
CREATE OR REPLACE PACKAGE pkg_gestion AS
  PROCEDURE ajouter_atelier(p_titre IN ateliers.titre%TYPE, p_id_atelier OUT ateliers.id_atelier%TYPE);
  PROCEDURE modifier_atelier(p_id_atelier IN ateliers.id_atelier%TYPE, p_titre IN ateliers.titre%TYPE);
  PROCEDURE supprimer_atelier(p_id_atelier IN ateliers.id_atelier%TYPE);
  PROCEDURE creer_groupe(p_id_atelier IN groupes.id_atelier%TYPE, p_nom IN groupes.nom_groupe%TYPE,
                         p_date IN groupes.date_atelier%TYPE, p_capacite IN groupes.capacite%TYPE,
                         p_id_groupe OUT groupes.id_groupe%TYPE);
  PROCEDURE modifier_capacite(p_id_groupe IN groupes.id_groupe%TYPE, p_capacite IN groupes.capacite%TYPE);
  PROCEDURE changer_statut_groupe(p_id_groupe IN groupes.id_groupe%TYPE, p_statut IN groupes.statut%TYPE);
  PROCEDURE cloturer_atelier(p_id_atelier IN ateliers.id_atelier%TYPE);
  PROCEDURE ajouter_etudiant(p_nom IN etudiants.nom%TYPE, p_prenom IN etudiants.prenom%TYPE,
                             p_email IN etudiants.email%TYPE, p_filiere IN etudiants.filiere%TYPE,
                             p_niveau IN etudiants.niveau%TYPE, p_id_etudiant OUT etudiants.id_etudiant%TYPE);
  PROCEDURE modifier_etudiant(p_id_etudiant IN etudiants.id_etudiant%TYPE, p_nom IN etudiants.nom%TYPE,
                              p_prenom IN etudiants.prenom%TYPE, p_email IN etudiants.email%TYPE,
                              p_filiere IN etudiants.filiere%TYPE, p_niveau IN etudiants.niveau%TYPE);
  PROCEDURE supprimer_etudiant(p_id_etudiant IN etudiants.id_etudiant%TYPE);
  PROCEDURE changer_statut_compte(p_id_etudiant IN etudiants.id_etudiant%TYPE,
                                  p_statut IN etudiants.statut_compte%TYPE);
  PROCEDURE annuler_inscription_responsable(p_id_inscription IN NUMBER);
  PROCEDURE afficher_groupes(p_id_atelier IN ateliers.id_atelier%TYPE);
  FUNCTION f_places_disponibles(p_id_groupe IN groupes.id_groupe%TYPE) RETURN NUMBER;
  PROCEDURE afficher_inscrits(p_id_groupe IN groupes.id_groupe%TYPE);
  PROCEDURE afficher_attente(p_id_groupe IN groupes.id_groupe%TYPE);
  PROCEDURE afficher_desistes(p_id_groupe IN groupes.id_groupe%TYPE);
  PROCEDURE afficher_statistiques;
  PROCEDURE afficher_ateliers_demandes;
END pkg_gestion;
/
