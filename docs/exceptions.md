# Exceptions et erreurs de l'application

## 1. Exceptions personnalisees declarees

| Exception | Procedure | Declenchee quand | Convertie en |
|---|---|---|---|
| e_deja_inscrit | inscrire_etudiant | Une inscription non annulee existe deja pour ce groupe | -20001 |
| e_ferme | inscrire_etudiant | Le groupe est a l'etat FERME | -20002 |
| e_meme_atelier | inscrire_etudiant | Inscription active dans un autre groupe du meme atelier | -20006 |
| e_profil_incomplet | inscrire_etudiant | Filiere ou niveau non renseigne | -20009 |
| e_compte_inactif | inscrire_etudiant | Compte etudiant non ACTIF | -20010 |
| e_capacite_invalide | modifier_capacite | Capacite nulle, negative ou inferieure aux confirmes | -20005 |

## 2. Codes d'erreur applicatifs (RAISE_APPLICATION_ERROR)

| Code | Signification | Procedure ou trigger | Message |
|---|---|---|---|
| -20001 | Etudiant deja inscrit a ce groupe | inscrire_etudiant | Etudiant deja inscrit a ce groupe. |
| -20002 | Inscriptions fermees | inscrire_etudiant | Les inscriptions sont fermees. |
| -20003 | Element introuvable | annuler_inscription | Inscription introuvable. |
| -20003 | Element introuvable | annuler_inscription_responsable | Inscription introuvable. |
| -20003 | Element introuvable | changer_mot_de_passe | Etudiant introuvable. |
| -20003 | Element introuvable | changer_statut_compte | Etudiant introuvable. |
| -20003 | Element introuvable | changer_statut_groupe | Groupe introuvable. |
| -20003 | Element introuvable | cloturer_atelier | Aucun groupe pour cet atelier. |
| -20003 | Element introuvable | creer_groupe | Atelier introuvable. |
| -20003 | Element introuvable | f_places_disponibles | Groupe introuvable. |
| -20003 | Element introuvable | inscrire_etudiant | Etudiant ou groupe introuvable. |
| -20003 | Element introuvable | modifier_atelier | Atelier introuvable. |
| -20003 | Element introuvable | modifier_capacite | Groupe introuvable. |
| -20003 | Element introuvable | modifier_etudiant | Etudiant introuvable. |
| -20003 | Element introuvable | modifier_profil | Etudiant introuvable. |
| -20003 | Element introuvable | pointer_presence | Inscription introuvable. |
| -20003 | Element introuvable | reinitialiser_mot_de_passe | Etudiant introuvable. |
| -20003 | Element introuvable | supprimer_atelier | Atelier introuvable. |
| -20003 | Element introuvable | supprimer_etudiant | Etudiant introuvable. |
| -20004 | Action interdite ou valeur invalide | ajouter_atelier | Un atelier porte deja ce titre. |
| -20004 | Action interdite ou valeur invalide | ajouter_etudiant | Cet e-mail existe deja. |
| -20004 | Action interdite ou valeur invalide | ajouter_etudiant | Niveau invalide. |
| -20004 | Action interdite ou valeur invalide | ajouter_etudiant | Nom, prenom et e-mail valide obligatoires. |
| -20004 | Action interdite ou valeur invalide | annuler_inscription | Cette inscription ne vous appartient pas. |
| -20004 | Action interdite ou valeur invalide | changer_mot_de_passe | Ancien mot de passe incorrect. |
| -20004 | Action interdite ou valeur invalide | changer_statut_compte | Statut de compte invalide. |
| -20004 | Action interdite ou valeur invalide | changer_statut_groupe | Statut invalide. |
| -20004 | Action interdite ou valeur invalide | creer_compte | Niveau invalide. |
| -20004 | Action interdite ou valeur invalide | creer_compte | Nom, prenom, e-mail valide et filiere obligatoires. |
| -20004 | Action interdite ou valeur invalide | creer_compte | Un compte existe deja pour cet e-mail. |
| -20004 | Action interdite ou valeur invalide | creer_groupe | Ce nom de groupe existe deja pour cet atelier. |
| -20004 | Action interdite ou valeur invalide | modifier_atelier | Un atelier porte deja ce titre. |
| -20004 | Action interdite ou valeur invalide | modifier_etudiant | Niveau invalide. |
| -20004 | Action interdite ou valeur invalide | modifier_etudiant | Nom, prenom et e-mail valide obligatoires. |
| -20004 | Action interdite ou valeur invalide | modifier_etudiant | Cet e-mail existe deja. |
| -20004 | Action interdite ou valeur invalide | modifier_profil | Filiere et niveau valides obligatoires. |
| -20004 | Action interdite ou valeur invalide | pointer_presence | Seule une inscription confirmee peut etre pointee. |
| -20004 | Action interdite ou valeur invalide | pointer_presence | Valeur attendue : O ou N. |
| -20004 | Action interdite ou valeur invalide | supprimer_atelier | Suppression refusee : des inscriptions existent. |
| -20004 | Action interdite ou valeur invalide | supprimer_etudiant | Suppression refusee : l'etudiant a des inscriptions. |
| -20004 | Action interdite ou valeur invalide | verifier_mot_de_passe | Le mot de passe doit contenir au moins 8 caracteres. |
| -20005 | Capacite invalide | creer_groupe | La capacite doit etre positive. |
| -20005 | Capacite invalide | modifier_capacite | Capacite invalide (inferieure aux confirmes ou nulle). |
| -20006 | Deja inscrit a un autre groupe du meme atelier | inscrire_etudiant | Deja inscrit a un autre groupe de ce meme atelier. |
| -20007 | Inscription deja annulee | annuler_inscription | Inscription deja annulee. |
| -20008 | Suppression d'inscription interdite | trigger trg_insc_no_delete | Suppression interdite : annulez l'inscription. |
| -20009 | Profil incomplet | inscrire_etudiant | Profil incomplet : renseignez votre filiere et votre niveau. |
| -20010 | Compte non actif | inscrire_etudiant | Compte non actif : contactez le responsable. |

## 3. Exceptions Oracle predefinies utilisees

| Exception | Code Oracle | Utilisation |
|---|---|---|
| NO_DATA_FOUND | ORA-01403 | SELECT INTO sans resultat, convertie en -20003 |
| DUP_VAL_ON_INDEX | ORA-00001 | Violation d'une unicite (ux_inscription_active, titre d'atelier, nom de groupe, e-mail), convertie en -20001 ou -20004 |
| OTHERS | | ROLLBACK puis RAISE : l'erreur inattendue est relancee sans modification |

## 4. Erreurs Oracle de contraintes et de privileges

| Erreur | Origine | Traitement |
|---|---|---|
| ORA-02290 | Contrainte CHECK (statut, niveau, capacite) | Evitee par les validations des procedures |
| ORA-02291 / ORA-02292 | Cles etrangeres | Evitees par les controles de suppression |
| ORA-04091 | Table en mutation dans un trigger | Evitee : le trigger de notification ne lit pas inscriptions |
| ORA-00060 | Interblocage | Evite par un ordre de verrouillage constant (groupe puis etudiant ou inscription) |
| ORA-00942, ORA-01031, PLS-00201 | Droits des roles ROLE_ETUDIANT et ROLE_RESPONSABLE | Refus attendus dans tests/test_privileges.sql |
