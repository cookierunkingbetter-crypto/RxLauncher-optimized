#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Verifica argumentos (Padrão: arm64 se não especificado)
if [ -z "${1:-}" ]; then
    echo "Uso: $0 /caminho/para/VulkanMod.jar [arquitetura (padrão: arm64)]"
    exit 1
fi

# Converte o caminho do JAR para absoluto antes de mudar de diretório
JAR_PATH="$(realpath "$1")"
shift
ARCHS=("${@:-arm64}") # Assume arm64 por padrão no RX Launcher

if [ ! -f "$JAR_PATH" ]; then
    echo "Erro: Arquivo não encontrado em $JAR_PATH"
    exit 1
fi

# Cria diretório temporário seguro dentro do cache do app/Termux
WORK_DIR="$(mktemp -d -t vkmodpatch.XXXXXX)"
trap 'rm -rf "$WORK_DIR"' EXIT
cd "$WORK_DIR"

echo "# Extraindo arquivos originais do VulkanMod..."
unzip -q "$JAR_PATH" 'META-INF/jars/lwjgl-*-natives-linux.jar' 'META-INF/jars/lwjgl-vulkan-*.jar'

# Detecta automaticamente a versão do LWJGL presente no mod (3.3.1, 3.3.2, 3.3.3, etc.)
VULKAN_JAR=$(ls META-INF/jars/lwjgl-vulkan-*.jar | head -n 1)
SHADERC_NATIVES=$(ls META-INF/jars/lwjgl-shaderc-*-natives-linux.jar | head -n 1)
VMA_NATIVES=$(ls META-INF/jars/lwjgl-vma-*-natives-linux.jar | head -n 1)

echo "# Atualizando lwjgl-vulkan..."
mkdir -p lwjgl-vulkan
unzip -q "$VULKAN_JAR" 'META-INF/*' fabric.mod.json -d lwjgl-vulkan
wget -q --show-progress "https://nightly.link/PojavLauncherTeam/lwjgl3/workflows/build-android/3.3.1/lwjgl3-android-modules.zip"
unzip -q lwjgl3-android-modules.zip lwjgl-vulkan/lwjgl-vulkan.jar
rm lwjgl3-android-modules.zip

mv lwjgl-vulkan/lwjgl-vulkan.jar "$VULKAN_JAR"
(cd lwjgl-vulkan && zip -qr "../$VULKAN_JAR" META-INF fabric.mod.json)
rm -rf lwjgl-vulkan

# Copia as bibliotecas nativas para as arquiteturas escolhidas
for ARCH in "${ARCHS[@]}"; do
    echo "# Baixando e aplicando nativos para: $ARCH"
    mkdir -p "linux/$ARCH/org/lwjgl/"{shaderc,vma}
    
    wget -q --show-progress "https://nightly.link"
    unzip -q "lwjgl3-android-natives-$ARCH.zip" libshaderc.so liblwjgl_vma.so
    rm "lwjgl3-android-natives-$ARCH.zip"
    
    mv libshaderc.so "linux/$ARCH/org/lwjgl/shaderc/"
    mv liblwjgl_vma.so "linux/$ARCH/org/lwjgl/vma/"
    
    zip -qgr "$SHADERC_NATIVES" "linux/$ARCH/org/lwjgl/shaderc"
    zip -qgr "$VMA_NATIVES" "linux/$ARCH/org/lwjgl/vma"
    rm -rf linux
done

echo "# Reempacotando o VulkanMod.jar..."
zip -qgr "$JAR_PATH" META-INF

echo "Concluído! Mod otimizado e pronto para o RX Launcher."
