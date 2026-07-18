# Hold'em Pro — Flutter + C++ (dart:ffi)

Texas Hold'em Poker : moteur C++ réutilisé, interface Flutter.

---

## Différence clé vs la version Android/Kotlin (JNI)

| Aspect | Kotlin + JNI | Flutter + dart:ffi |
|---|---|---|
| Chargement lib | `System.loadLibrary("poker_native")` dans Kotlin | `DynamicLibrary.open('libpoker_native.so')` dans Dart |
| Déclarations | `external fun nativeCreate(): Long` par fonction | `lookupFunction<NativeType, DartType>('nom_c')` |
| Passage du pointeur | `jlong ptr` dans chaque méthode JNI | `Pointer<Void>` Dart, géré par `PokerEngine` |
| Bridge | `poker_jni.cpp` avec `JNIEnv*`, `jobject` | `poker_ffi.cpp` — fonctions C pures, pas de JNI |
| MainActivity | Charges lourdes de déclarations | 3 lignes (extend FlutterActivity) |

**Résumé** : dart:ffi est plus direct — Dart parle C sans passer par la JVM.

---

## Architecture

```
poker_flutter/
├── android/app/src/main/cpp/
│   ├── poker_engine.h/.cpp    Moteur C++ (identique à la version Kotlin)
│   ├── poker_ffi.cpp          Wrapper C pur (pas de JNIEnv*)
│   └── CMakeLists.txt
├── lib/
│   ├── engine/
│   │   ├── poker_ffi.dart     Bindings dart:ffi (DynamicLibrary + lookupFunction)
│   │   └── game_state.dart    Modèles Dart (parsing JSON)
│   ├── providers/
│   │   └── game_provider.dart ChangeNotifier + persistance SharedPreferences
│   └── ui/
│       ├── screens/           LobbyScreen + GameScreen
│       └── widgets/           PlayingCard + PlayerTile + ActionBar
└── pubspec.yaml
```

---

## Installation

### 1. Prérequis

- **Flutter 3.22+** : `flutter --version`  
  Si absent : https://docs.flutter.dev/get-started/install
- **Android Studio** avec NDK `28.2.13676358` et CMake `3.22.1`
- `flutter doctor` doit afficher ✓ sur Android toolchain

### 2. Installer les dépendances Dart

```bash
cd poker_flutter
flutter pub get
```

### 3. Vérifier le NDK

Dans Android Studio → SDK Manager → SDK Tools → NDK (Side by side) → `28.2.13676358`

Ou via ligne de commande :
```bash
sdkmanager "ndk;28.2.13676358"
```

### 4. Lancer

```bash
# Sur émulateur ou appareil connecté
flutter run

# Build release APK
flutter build apk --release
```

La première compilation prend 2-3 min (CMake compile le C++).

---

## Débogage du C++

```bash
# Logs natifs en temps réel
flutter run --verbose 2>&1 | grep -E "(poker|NDK|jni|native)"

# LLDB (débogage C++ dans Android Studio)
# Run → Edit Configurations → Debugger → Dual
```

---

## Erreurs fréquentes

**`Invalid argument(s): Failed to lookup symbol 'poker_create'`**  
→ Le `.so` n'est pas chargé. Vérifier que `abiFilters` inclut l'ABI de l'émulateur (`x86_64`).

**`Looking up a symbol that doesn't exist`**  
→ La fonction n'a pas `__attribute__((visibility("default")))` dans `poker_ffi.cpp`.

**`flutter pub get` échoue sur `ffi: ^2.1.3`**  
→ Mettre à jour Flutter : `flutter upgrade`

**CMake introuvable**  
→ SDK Manager → SDK Tools → CMake → installer `3.22.1`
