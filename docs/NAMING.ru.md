# Имена проекта LibeNet Nebula

| Компонент | Название |
|---|---|
| Бренд | LibeNet |
| Мессенджер | LibeNet Nebula |
| Название продукта | Nebula |
| Flutter package | `libenet_nebula` |
| FFI Dart/Rust | `libenet_bridge` |
| Rust-сетевое ядро | `libenet_pulse` |
| Rust-криптография | `libenet_crypto` |
| Android applicationId | `app.libenet.nebula` |
| iOS/macOS bundle ID | `app.libenet.nebula` |
| Linux application ID | `app.libenet.nebula` |
| Android flavor | `nebula` |

`libenet_pulse` — встраиваемая библиотека, не отдельный сервер.

При изменении Rust API нужно перегенерировать FFI-код.
Временные иконки остаются от прежней графики LibeNet до утверждения отдельной иконки Nebula.
В репозитории сохраняются юридические уведомления об авторах и лицензиях исходных компонентов.

## Проверка

```sh
python3 scripts/check_rebrand.py
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --flavor nebula
cargo check --manifest-path native/libenet_bridge/rust/Cargo.toml
cargo test --manifest-path native/libenet_pulse/Cargo.toml
```

Сборка Flutter/Rust и проверка подключения к MAX в данном окружении не запускались.
