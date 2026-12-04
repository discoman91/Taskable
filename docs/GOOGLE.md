# Connexion Google (Drive et Tasks)

À faire une fois, dans <https://console.cloud.google.com>.

1. Créer un projet « Taskable ».
2. **API et services › Bibliothèque** : activer **Google Drive API** et **Google Tasks API**.
3. **Écran de consentement OAuth** : type « Externe », ajouter les champs d'application
   `.../auth/drive.appdata` et `.../auth/tasks.readonly`, et votre adresse dans les
   utilisateurs de test.
4. **Identifiants › Créer des identifiants › ID client OAuth** :
   - **Android** : nom de paquet `com.benoit.taskable`, empreinte SHA-1 du keystore de
     debug partagé :

     ```
     keytool -list -v -keystore C:\Developpement\.android\debug.keystore -alias androiddebugkey -storepass android
     ```

   - **Application Web** : son ID va dans `GOOGLE_WEB_CLIENT_ID` (Android).
   - **Application de bureau** : ID et secret dans `GOOGLE_DESKTOP_CLIENT_ID` et
     `GOOGLE_DESKTOP_CLIENT_SECRET` (Windows).
5. Copier `config.example.json` en `config.json` et le remplir. `config.json` n'est
   jamais commité.

## Ce que fait l'application

- **Import Google Tasks** : lecture seule ; toutes les listes et toutes les tâches
  (terminées, masquées et attribuées comprises). Un nouvel import met à jour sans
  doublon ; une tâche supprimée dans Taskable n'est pas réimportée.
- **Synchronisation** entre appareils : fichier `taskable_db.json` dans l'espace caché
  de l'application sur Google Drive.
- Google Tasks ne transmet ni l'heure, ni la répétition, ni l'étoile : elles restent
  dans Taskable.
- Windows : le jeton de rafraîchissement est gardé dans les préférences de l'appareil
  (non chiffré).
