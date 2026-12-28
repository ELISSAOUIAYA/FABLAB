-- Renvoie le taux de remplissage global de tous les groupes.
CREATE OR REPLACE FUNCTION f_taux_remplissage_global RETURN NUMBER IS
v_inscrits NUMBER;
v_capacite groupes.capacite%TYPE;
BEGIN
SELECT COUNT(*) INTO v_inscrits
FROM inscriptions
WHERE statut = 'CONFIRMEE';
SELECT NVL(SUM(capacite), 0) INTO v_capacite
FROM groupes;
RETURN ROUND(100 * v_inscrits / NULLIF(v_capacite, 0), 1);
END f_taux_remplissage_global;
/

-- Affiche les groupes qui ont encore des places libres.
CREATE OR REPLACE PROCEDURE p_liste_places_libres IS
CURSOR c_groupes IS
SELECT g.id_groupe,
a.titre,
g.nom_groupe,
g.capacite - COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) AS places_libres
FROM groupes g
JOIN ateliers a ON a.id_atelier = g.id_atelier
LEFT JOIN inscriptions i ON i.id_groupe = g.id_groupe
GROUP BY g.id_groupe, a.titre, g.nom_groupe, g.capacite
HAVING g.capacite - COUNT(CASE WHEN i.statut = 'CONFIRMEE' THEN 1 END) > 0
ORDER BY g.id_groupe;
r_groupe c_groupes%ROWTYPE;
BEGIN
OPEN c_groupes;
LOOP
FETCH c_groupes INTO r_groupe;
EXIT WHEN c_groupes%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(r_groupe.titre || ' - ' || r_groupe.nom_groupe
|| ' : ' || r_groupe.places_libres || ' place(s) libre(s)');
END LOOP;
CLOSE c_groupes;
END p_liste_places_libres;
/
