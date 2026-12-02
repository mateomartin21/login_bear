# Pintor de Nocturna

![El pintor del login en Android, en reposo y cubriéndose los ojos](gestos-android.webp)

El dibujo y sus animaciones se editan en `scene.rml`. Desde la raíz del proyecto, valida la escena con la CLI de Rive y exporta el archivo que carga Flutter:

```sh
rive design/nocturna-painter --verify
python design/nocturna-painter/build_asset.py
```

| Entrada | Respuesta |
| --- | --- |
| `isChecking` | Inclina el rostro hacia el correo. |
| `numLook` (0–100) | Desplaza las pupilas siguiendo la escritura. |
| `isHandsUp` | El pincel y la paleta se desvanecen al subir las manos. Los dedos se abren sobre los ojos y los pliegues siguen el giro de las muñecas. |
| `isSubmitting` | La muñeca mueve el pincel mientras responde Firebase. |
| `trigFail` | Frunce el ceño, aprieta los labios y niega con la cabeza. |
| `trigSuccess` | Sonríe y saluda con la boina. El pañuelo sigue el movimiento. |

El evento `loginSuccessComplete` marca el final del saludo después de la autenticación.

Con un emulador Android encendido, `flutter test -d emulator-5554 integration_test/painter_login_test.dart` comprueba las seis entradas, el cambio rápido de foco y la emisión única del evento de éxito.
