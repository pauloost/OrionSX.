# OrionSX — Etapa 1: Fundação reproduzível

## Objetivo do portão

Fixar uma base Android ARM64 reproduzível antes de alterar identidade, UX ou
configurações do emulador. O núcleo adotado é o ARMSX2, derivado do PCSX2 e
licenciado sob GPL-3.0, no commit imutável
`583aae77e5bff18d769d28db37c4f757e448db0f`.

## Estado verificado em 29 de julho de 2026

- O histórico OrionSX deriva do commit-base fixado, sem troca silenciosa de origem.
- Gradle, AGP, Kotlin, SDK, NDK, CMake e os dois JDKs estão registrados em
  `platforms/android/orionsx-toolchain.lock`.
- O conflito de CMake do workflow foi corrigido: o CI agora instala 3.22.1, a
  mesma versão exigida por `app/build.gradle.kts`.
- O workflow oficial `30154319211`, job Android `89669778943`, compilou esse
  commit com sucesso.
- O ZIP oficial foi conferido contra o digest publicado pelo GitHub:
  `d086c787ec85008d5e49ae38aa5a2c333a4380cd74f1c813ee813e7dfa4a86c2`.
- O APK sideload de referência tem SHA-256
  `f5e32a5ea28d44c0dce436ae788ec52869644254a63085e7e02a1224f838b0ee`.
- O APK de referência passou em `apksigner`, `zipalign -P 16`, manifesto
  (`minSdk 26`, `targetSdk 37`) e presença exclusiva do núcleo `arm64-v8a`.
- O preview OrionSX usa por padrão o flavor `Play`, que continua sideloadable
  mas seleciona BIOS/jogos pelas APIs de documentos do Android e não solicita
  `MANAGE_EXTERNAL_STORAGE` nem `REQUEST_INSTALL_PACKAGES`.
- O workflow OrionSX compila separadamente os núcleos de páginas 4 KiB e
  16 KiB; a etapa local de QA os mescla, alinha e assina em um APK universal.

## Como reproduzir

Pré-requisitos:

1. Temurin JDK 17.0.19+10 para iniciar o Gradle.
2. Temurin JDK 21.0.7+6 para o daemon fixado pelo projeto.
3. Android SDK 37, Build Tools 37.0.0, NDK 28.2.13676358 e CMake 3.22.1.
4. Rust 1.97.1 com o alvo `aarch64-linux-android`.
5. Dependências do shaderc sincronizadas pelo script oficial.

Comandos, a partir de `platforms/android`:

```bash
python3 app/src/main/cpp/3rdparty/shaderc/utils/git-sync-deps
rustup toolchain install 1.97.1 --profile minimal --target aarch64-linux-android
./gradlew :app:assembleRelease --stacktrace
```

Para os dois núcleos OrionSX de prévia:

```bash
ORIONSX_FLAVOR=Play tools/build-orionsx-cores.sh
```

Validação do contrato e de um APK:

```bash
tools/orionsx-verify-stage1.sh
tools/orionsx-verify-stage1.sh caminho/para/app-github-release.apk
```

## Limite real deste ambiente

O Gradle não consegue abrir os repositórios Maven a partir deste contêiner,
embora downloads HTTPS verificados por checksum funcionem. Isso é uma
restrição de rede do ambiente, não uma falha do código: o mesmo commit e a
mesma matriz de ferramentas passaram no GitHub Actions oficial.

Também não há Android, emulador ARM64 nem RedMagic conectado por ADB. Portanto,
a instalação física e o teste Vulkan/touch no RedMagic 10 Pro continuam sendo
um critério de dispositivo, não executado aqui. Nenhum resultado de instalação
ou desempenho foi inventado.

## Critério para avançar

A fundação de código e empacotamento está validada. Antes de chamar um APK
personalizado de “OrionSX pronto”, ainda são obrigatórios:

1. compilar as mudanças OrionSX em CI auditável;
2. instalar essa compilação em um Android ARM64;
3. testar BIOS própria do usuário, jogo legalmente obtido, Vulkan, áudio,
   suspensão/retomada e controles por toque no RedMagic 10 Pro.
