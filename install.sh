#!/bin/sh
# Instalador do Grow para macOS (Apple Silicon).
#
# Uso (Terminal):
#   curl -fsSL https://raw.githubusercontent.com/growsoftaware/grow-releases/main/install.sh | sh
#
# Le o manifesto da ultima release (latest.json), baixa o .dmg, confere o
# SHA-256, copia o Grow.app para /Applications e abre o app.
#
# Por que por aqui e nao pelo navegador: o navegador poe o arquivo em
# quarentena e o Gatekeeper barra apps sem assinatura. Um download feito pelo
# curl nao entra em quarentena.
#
# Publicado no repositorio growsoftaware/grow-releases por scripts/publish-release.sh.
set -eu

MANIFEST_URL="${GROW_MANIFEST_URL:-https://github.com/growsoftaware/grow-releases/releases/latest/download/latest.json}"
TARGET="macos-aarch64"

log() { printf '\033[32m==>\033[0m %s\n' "$1"; }
err() { printf '\033[31mErro:\033[0m %s\n' "$1" >&2; exit 1; }

# Valor de uma chave de texto do manifesto (um par "chave": "valor" por linha).
field() {
    printf '%s\n' "$MANIFEST" | sed -n "s/^[[:space:]]*\"$1\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*\$/\\1/p" | head -n 1
}

main() {
    [ "$(uname -s)" = "Darwin" ] || err "este instalador é para macOS. No Windows, use o comando do PowerShell."
    [ "$(uname -m)" = "arm64" ] || err "o Grow para macOS só existe para Apple Silicon (M1 ou mais novo)."

    log "Procurando a última versão do Grow..."
    MANIFEST="$(curl -fsSL --retry 3 --connect-timeout 10 "$MANIFEST_URL")" \
        || err "não consegui ler $MANIFEST_URL"
    VERSION="$(field version)"
    URL="$(field "$TARGET-url")"
    SHA256="$(field "$TARGET-sha256" | tr 'A-F' 'a-f')"
    [ -n "$URL" ] || err "o manifesto da release não traz o instalador do macOS."
    printf '%s' "$SHA256" | grep -Eq '^[0-9a-f]{64}$' \
        || err "o manifesto da release não traz um SHA-256 válido."

    TMP="$(mktemp -d)"
    MNT="$TMP/mnt"
    cleanup() {
        [ -d "$MNT" ] && hdiutil detach "$MNT" -quiet -force >/dev/null 2>&1 || true
        rm -rf "$TMP"
    }
    trap cleanup EXIT

    log "Baixando o Grow $VERSION..."
    curl -fL --retry 3 --progress-bar -o "$TMP/Grow.dmg" "$URL" || err "o download falhou."
    ACTUAL="$(shasum -a 256 "$TMP/Grow.dmg" | awk '{ print $1 }')"
    [ "$ACTUAL" = "$SHA256" ] || err "o arquivo baixado não confere com o SHA-256 da release. Tente de novo."

    DEST_DIR="${GROW_INSTALL_DIR:-/Applications}"
    if [ ! -w "$DEST_DIR" ]; then
        DEST_DIR="$HOME/Applications"
        mkdir -p "$DEST_DIR"
    fi
    DEST="$DEST_DIR/Grow.app"

    log "Instalando em $DEST..."
    mkdir "$MNT"
    hdiutil attach "$TMP/Grow.dmg" -nobrowse -readonly -quiet -mountpoint "$MNT" \
        || err "não consegui abrir o .dmg."
    [ -d "$MNT/Grow.app" ] || err "o .dmg não contém o Grow.app."

    # Copia primeiro para o lado e só então troca: se a cópia falhar, a versão
    # instalada continua lá. Os dados do usuário ficam fora do .app.
    NEW="$DEST_DIR/.Grow.app.new"
    rm -rf "$NEW"
    ditto "$MNT/Grow.app" "$NEW"
    if [ -d "$DEST" ]; then
        osascript -e 'tell application id "io.thecraftlab.grow" to quit' >/dev/null 2>&1 || true
        sleep 1
        rm -rf "$DEST"
    fi
    mv "$NEW" "$DEST"
    xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true

    if [ -n "${GROW_NO_OPEN:-}" ]; then
        log "Grow $VERSION instalado."
    else
        log "Grow $VERSION instalado. Abrindo..."
        open "$DEST"
    fi
}

main "$@"
