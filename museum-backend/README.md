# Museo nocturno

Galería Flutter y API local de Spring Boot. La colección reúne pinturas, grabados y objetos de [The Met Open Access](https://www.metmuseum.org/hubs/open-access). Explora por técnica, sigue los recorridos temáticos y abre las pistas de observación en las fichas.

El catálogo entrega la URL pública HTTPS de cada imagen en The Met como `imageUrl`. Flutter usa `imageAsset` como respaldo local si falla la descarga y para procesar el efecto Trama.

## Ejecutar

Con Java 21 y Maven, desde `museum-backend/`:

```sh
mvn verify
java -jar target/museum-backend-0.1.0.jar
```

Para probar el login completo en local, inicia Firebase Auth Emulator desde `museum-backend/`:

```sh
npx firebase-tools emulators:start --only auth --project demo-museo-nocturno
```

Desde la raíz del repositorio, en otro terminal:

```sh
flutter run -d chrome --web-hostname localhost --web-port 7357 -t lib/museum_main.dart --dart-define=MUSEUM_AUTH_EMULATOR=true
```

Para servir una compilación web existente desde `build/web`, ejecuta
`python museum-backend/serve_demo.py` desde la raíz del repositorio.

Selecciona **Crear cuenta** en el login para registrar un correo de prueba terminado en `@tecdesoftware.edu.mx`. El emulador conserva las cuentas hasta que se detiene. Para probar en Chrome contra un proyecto real, omite la bandera del emulador y proporciona las opciones web de Firebase por `--dart-define-from-file` con las claves `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID` y `FIREBASE_PROJECT_ID`.

Para Android, inicia el dispositivo virtual y ejecuta `flutter run -t lib/museum_main.dart --dart-define=MUSEUM_AUTH_EMULATOR=true`. La app usa `10.0.2.2:8091` para el catálogo y `10.0.2.2:9099` para la autenticación local. En un celular físico con Firebase configurado, puedes exponer la API en tu red local con `MUSEUM_BIND=0.0.0.0` y pasar `--dart-define=MUSEUM_API=http://IP_DE_TU_PC:8091` a Flutter. La API local almacena los álbumes en un espacio compartido y admite solicitudes sin autenticación.

Por defecto se guardan los cambios en `museum-backend/data/` con H2. Para usar PostgreSQL, crea una base vacía, define `MUSEUM_DB_URL` con su URL JDBC y configura `MUSEUM_DB_USER` y `MUSEUM_DB_PASSWORD` en el entorno del backend.

### Iniciar sesión con Notion

1. Crea una [conexión pública de Notion](https://developers.notion.com/guides/authorization/overview) y registra la URL de retorno de Spring Boot, por ejemplo `https://api.example.com/api/auth/notion/callback`. La URL debe coincidir exactamente con la que configures en el servidor. Usa acceso mínimo a la identidad de la persona. Nocturna no lee páginas.
2. En el entorno de Spring Boot, define `MUSEUM_NOTION_CLIENT_ID`, `MUSEUM_NOTION_CLIENT_SECRET` y `MUSEUM_NOTION_REDIRECT_URI`. Para Firebase real, apunta `GOOGLE_APPLICATION_CREDENTIALS` al archivo JSON de una cuenta de servicio del mismo proyecto Firebase que usa Flutter. Conserva el secreto y el archivo en el servidor, fuera del repositorio.
3. Reinicia el backend y apunta la app al mismo servicio con `--dart-define=MUSEUM_API=https://api.example.com`. En Android o iOS pulsa **Continuar con Notion**, autoriza en el navegador y comprueba que vuelve a Nocturna. En **Configuración** debe aparecer **Cuenta de Notion** y un UID con prefijo `notion:`.

Para usar Firebase Auth Emulator, activa `MUSEUM_AUTH_EMULATOR=true` en Spring Boot y Flutter y conserva el backend en `127.0.0.1`. En la demo de Android con Spring Boot en el puerto `8093`, registra `http://localhost:8093/api/auth/notion/callback` en Notion y usa esa misma URI en el backend. Con Android iniciado, ejecuta `adb reverse tcp:8093 tcp:8093` para que el navegador del dispositivo alcance el servidor. Arranca Flutter con `--dart-define=MUSEUM_API=http://10.0.2.2:8093`. Si usas otro puerto, cambia las tres direcciones.

En PowerShell, introduce el secreto en la misma sesión que usas para arrancar Spring Boot. El comando lo pide con la entrada oculta.

```powershell
$env:MUSEUM_NOTION_CLIENT_SECRET = [System.Net.NetworkCredential]::new('', (Read-Host 'Secreto de Notion' -AsSecureString)).Password
```

### Cargar imágenes de obras

En Supabase Storage, usa un bucket público llamado `productos`. Configura `MUSEUM_SUPABASE_URL` con la URL del proyecto y `MUSEUM_SUPABASE_KEY` con una clave de servidor. Ambas variables se leen en Spring Boot al arrancar. La clave se guarda en el entorno del servidor.

Para la prueba local con Firebase Auth Emulator, arranca Spring Boot con `MUSEUM_AUTH_EMULATOR=true` y Flutter con `--dart-define=MUSEUM_AUTH_EMULATOR=true`. Para un proyecto Firebase real configura `MUSEUM_FIREBASE_API_KEY` en Spring Boot con la API key del proyecto Firebase y desactiva el modo emulador en ambos procesos.

Desde **Administrar obras → Nueva obra** o **Editar**, pulsa **Seleccionar imagen** y elige una imagen JPEG, PNG o WebP de hasta 6 MB. **Guardar** envía el archivo y el token de Firebase a Spring Boot. El servidor verifica la sesión, sube el archivo a `productos/obras/` y guarda la URL pública en `artworks.image_url`. Puedes comprobar la coincidencia entre el nombre del objeto del bucket y el final de `imageUrl` en `GET /api/artworks`. La opción de pegar una URL HTTPS sigue disponible para archivos que ya están alojados. Eliminar una ficha del catálogo conserva el archivo en Storage.

En **Explorar**, abre una obra o inicia un recorrido guiado. En **Álbumes**, elige obras, ajusta el orden y guarda el álbum. Usa el lápiz para editarlo o borrarlo.
