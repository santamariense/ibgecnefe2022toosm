#!/usr/bin/env bash
set -u

URL="https://raw.githubusercontent.com/santamariense/ibgecnefe2022toosm/refs/heads/main/other_tools/josm_plugins/cnefe-2022/dist/cnefe.jar" #"https://nuvem.umbraosm.com.br/public.php/dav/files/wRaAcA6cmwETDxX"

MAC_PLUGINS_DIR="$HOME/Library/JOSM/plugins"
LEGACY_PLUGINS_DIR="$HOME/.josm/plugins"
XDG_PLUGINS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/JOSM/plugins"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

sanitize_filename() {
    local name="$1"
    name="${name##*/}"
    name="$(printf '%s' "$name" | tr -d '\r\n' | tr -c 'A-Za-z0-9._-' '_')"
    printf '%s' "$name"
}

extract_remote_filename() {
    local headers_file="$1"
    local effective_url="$2"
    local candidate=""

    if [ -f "$headers_file" ]; then
        local cd_line
        cd_line="$(grep -i '^content-disposition:' "$headers_file" | tail -n 1 || true)"

        if [ -n "$cd_line" ]; then
            # RFC 5987: filename*=UTF-8''...
            if [[ "$cd_line" =~ filename\*=[^[:space:]\;]+ ]]; then
                candidate="${BASH_REMATCH[0]}"
                candidate="${candidate#*=}"
                candidate="${candidate#*\'\'}"
                candidate="$(printf '%b' "${candidate//%/\\x}" 2>/dev/null || printf '%s' "$candidate")"
            fi

            # Fallback para filename="..." ou filename=...
            if [ -z "$candidate" ] && [[ "$cd_line" =~ filename=(\"([^\"]+)\"|([^[:space:]\;]+)) ]]; then
                if [ -n "${BASH_REMATCH[2]:-}" ]; then
                    candidate="${BASH_REMATCH[2]}"
                else
                    candidate="${BASH_REMATCH[3]}"
                fi
            fi
        fi
    fi

    if [ -z "$candidate" ] && [ -n "$effective_url" ]; then
        local clean_url="${effective_url%%\?*}"
        clean_url="${clean_url%/}"
        local last_seg="${clean_url##*/}"
        case "$last_seg" in
            *.jar) candidate="$last_seg" ;;
        esac
    fi

    candidate="$(sanitize_filename "$candidate")"

    if [ -n "$candidate" ] && [ "$candidate" != "." ] && [ "$candidate" != ".." ]; then
        case "$candidate" in
            *.jar) ;;
            *) candidate="${candidate}.jar" ;;
        esac
        printf '%s' "$candidate"
        return 0
    fi

    return 1
}

download_plugin() {
    local target_url="$1"
    local out_file="$2"
    local out_headers="$3"
    local out_url_file="$4"

    curl -fsSL \
        -D "$out_headers" \
        -o "$out_file" \
        -w "%{http_code}\n%{url_effective}" \
        "$target_url" > "$out_url_file" 2>/dev/null || true
}

list_plugins_in_dir() {
    local dir="$1"
    echo "Plugins (.jar) encontrados em '$dir':"
    if [ ! -d "$dir" ]; then
        echo "  (Pasta ainda não existe; será criada se você confirmar)"
        return
    fi

    local found_any=0
    local filepath
    while IFS= read -r filepath; do
        [ -n "$filepath" ] || continue
        echo "  - $(basename "$filepath")"
        found_any=1
    done < <(find "$dir" -maxdepth 1 -type f -name "*.jar" 2>/dev/null | sort)

    if [ "$found_any" -eq 0 ]; then
        echo "  (Nenhum arquivo .jar encontrado)"
    fi
}

COLLECTED_DIRS=()

add_unique_dir() {
    local candidate="$1"
    [ -n "$candidate" ] || return 0
    local item
    for item in "${COLLECTED_DIRS[@]:-}"; do
        [ "$item" = "$candidate" ] && return 0
    done
    COLLECTED_DIRS+=("$candidate")
}

# Coleta apenas pastas terminadas imediatamente em /plugins pertencentes ao JOSM no macOS
collect_josm_plugin_dirs() {
    COLLECTED_DIRS=()

    [ -d "$MAC_PLUGINS_DIR" ] && add_unique_dir "$MAC_PLUGINS_DIR"
    [ -d "$LEGACY_PLUGINS_DIR" ] && add_unique_dir "$LEGACY_PLUGINS_DIR"
    [ -d "$XDG_PLUGINS_DIR" ] && add_unique_dir "$XDG_PLUGINS_DIR"

    local found
    while IFS= read -r found; do
        [ -n "$found" ] || continue
        case "$found" in
            */org/openstreetmap/josm/plugins|*/build/*|*/Downloads/*|*/github/*)
                continue
                ;;
        esac
        add_unique_dir "$found"
    done < <(
        find "$HOME" \
            \( -path "$HOME/Library/Caches" -o -path "$HOME/.Trash" -o -path "$HOME/Downloads" -o -path "$HOME/github" -o -path "*/.git" -o -path "*/node_modules" \) -prune \
            -o -type d -iname "plugins" -ipath "*josm*" -prune -print 2>/dev/null
    )
}

detect_unambiguous_dir() {
    if [ "${#COLLECTED_DIRS[@]}" -eq 1 ]; then
        if [ "${COLLECTED_DIRS[0]}" = "$MAC_PLUGINS_DIR" ] && [ ! -d "$LEGACY_PLUGINS_DIR" ] && [ ! -d "$XDG_PLUGINS_DIR" ]; then
            printf '%s' "${COLLECTED_DIRS[0]}"
            return 0
        fi
    fi
    return 1
}

echo "=== Instalador de Plugin do JOSM (CNEFE 2022) - macOS ==="
echo ""

# 1. Baixar o arquivo do servidor
echo "Baixando plugin de:"
echo "  $URL"
echo ""

TMP_DOWNLOAD="$TMP_DIR/plugin_download"
TMP_HEADERS="$TMP_DIR/headers.txt"
TMP_META="$TMP_DIR/curl_meta.txt"

download_plugin "$URL" "$TMP_DOWNLOAD" "$TMP_HEADERS" "$TMP_META"
HTTP_CODE="$(sed -n '1p' "$TMP_META" 2>/dev/null || true)"
EFFECTIVE_URL="$(sed -n '2p' "$TMP_META" 2>/dev/null || true)"

if [ ! -s "$TMP_DOWNLOAD" ] || [ -z "$HTTP_CODE" ] || [ "$HTTP_CODE" -ge 400 ] 2>/dev/null; then
    : > "$TMP_HEADERS"
    : > "$TMP_META"
    : > "$TMP_DOWNLOAD"
    download_plugin "${URL%/}/download" "$TMP_DOWNLOAD" "$TMP_HEADERS" "$TMP_META"
    HTTP_CODE="$(sed -n '1p' "$TMP_META" 2>/dev/null || true)"
    EFFECTIVE_URL="$(sed -n '2p' "$TMP_META" 2>/dev/null || true)"
fi

if [ ! -s "$TMP_DOWNLOAD" ] || [ -z "$HTTP_CODE" ] || [ "$HTTP_CODE" -ge 400 ] 2>/dev/null; then
    echo "Erro: não foi possível baixar o arquivo do servidor (código HTTP: ${HTTP_CODE:-falha})."
    echo "Verifique sua conexão com a internet ou se o link público ainda está ativo."
    exit 1
fi

if head -c 256 "$TMP_DOWNLOAD" | grep -qiE "<!doctype html|<html"; then
    echo "Aviso: o servidor retornou uma página HTML em vez de um arquivo binário direto."
    echo "Se o link apontar para uma pasta ou arquivo protegido, baixe o .jar manualmente no navegador."
    exit 1
fi

FINAL_FILENAME="$(extract_remote_filename "$TMP_HEADERS" "$EFFECTIVE_URL" || true)"
if [ -z "$FINAL_FILENAME" ]; then
    FINAL_FILENAME="cnefe2022.jar"
fi

echo "Nome original do arquivo identificado: $FINAL_FILENAME"
echo ""

# 2. Detectar pastas de plugins do JOSM
collect_josm_plugin_dirs

TARGET_DIRS=()
MULTI_MODE=0

if [ "${#COLLECTED_DIRS[@]}" -eq 0 ]; then
    echo "Nenhuma pasta de plugins do JOSM foi encontrada automaticamente."
    echo "Como não foi possível detectar a pasta correta, o arquivo será copiado para as pastas possíveis:"
    echo "  - $MAC_PLUGINS_DIR"
    echo "  - $LEGACY_PLUGINS_DIR"
    TARGET_DIRS=("$MAC_PLUGINS_DIR" "$LEGACY_PLUGINS_DIR")
    MULTI_MODE=1
else
    SINGLE_DIR="$(detect_unambiguous_dir || true)"
    if [ -n "$SINGLE_DIR" ]; then
        echo "Pasta única detectada: $SINGLE_DIR"
        TARGET_DIRS=("$SINGLE_DIR")
        MULTI_MODE=0
    else
        echo "Não foi possível detectar uma única pasta com segurança (múltiplas pastas encontradas):"
        for d in "${COLLECTED_DIRS[@]}"; do
            echo "  - $d"
        done
        echo "O arquivo '$FINAL_FILENAME' será inserido em TODAS as pastas possíveis acima após sua confirmação."
        TARGET_DIRS=("${COLLECTED_DIRS[@]}")
        MULTI_MODE=1
    fi
fi

echo ""

# 3. Listar outros plugins já presentes em cada pasta alvo
for dir in "${TARGET_DIRS[@]}"; do
    list_plugins_in_dir "$dir"
    echo ""
done

# 4. Pedir confirmação do usuário
if [ "$MULTI_MODE" -eq 1 ]; then
    read -r -p "Confirmar a cópia de '$FINAL_FILENAME' para TODAS as ${#TARGET_DIRS[@]} pastas listadas? [s/N]: " CONFIRM
else
    read -r -p "Confirmar a instalação de '$FINAL_FILENAME' em '${TARGET_DIRS[0]}'? [s/N]: " CONFIRM
fi

case "$CONFIRM" in
    [sS]|[sS][iI][mM]) ;;
    *)
        echo "Instalação cancelada. Nenhum arquivo foi copiado."
        exit 0
        ;;
esac

# 5. Copiar o arquivo para todas as pastas alvo
COPIED_ANY=0
for dir in "${TARGET_DIRS[@]}"; do
    mkdir -p "$dir"
    dest="$dir/$FINAL_FILENAME"
    if cp "$TMP_DOWNLOAD" "$dest"; then
        chmod 644 "$dest"
        echo "Copiado com sucesso para: $dest"
        COPIED_ANY=1
    else
        echo "Erro ao copiar o arquivo para '$dest'."
    fi
done

if [ "$COPIED_ANY" -eq 0 ]; then
    echo "Falha ao copiar o arquivo em todas as pastas."
    exit 1
fi

# 6. Instruções finais
echo ""
echo "===================================================================="
echo "Próximos passos:"
echo "Abra o JOSM -> F12 -> Plugins -> Ative/Atualize o plugin CNEFE 2022."
echo "===================================================================="
