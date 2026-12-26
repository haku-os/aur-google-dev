# aur-google-dev

Herramientas propias y configuración idempotente del sistema para la Suite Google Dev en Arch Linux.

## Binarios

- `google-dev-setup [--root <prefijo>] [--check]`: configura Java 21 por defecto, grupo `adbusers` y membresía `kvm,adbusers` para usuarios no-root de `wheel`, aprovisiona componentes base de `/opt/android-sdk` vía `sdkmanager` (sin `chmod -R g+rwX`), asegura el enlace global `/usr/local/bin/google-chrome`, verifica/instala el SDK Python `google-antigravity` y comprueba `/dev/kvm`.
- `rf-android-backup`: respaldo/movimiento verificado byte-a-byte vía ADB (Wi-Fi, Tailscale o USB) de fotos, videos y medios de WhatsApp (multi-perfil) con permisos abiertos en destino.

Los paquetes de terceros (JDK, Kotlin, Gradle, `android-tools`, `android-udev`, Android Studio Canary, Antigravity, `gcloud`, `firebase`, Chrome) **no** viven aquí: se declaran en el catálogo global de paquetes.

## Pruebas

```bash
make check
make test
make DESTDIR=/tmp/stage install
```
