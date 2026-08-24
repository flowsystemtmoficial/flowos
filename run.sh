#!/bin/bash

# ==========================================
# 🚀 FlowOS - CLI de Inicialização Rápida
# ==========================================

# Garante que o script rode sempre na pasta correta
cd "$(dirname "$0")"
ROOT_DIR="$(pwd)"

# Carrega o NVM para garantir que o npx e node sejam encontrados no shell script
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  source "$HOME/.nvm/nvm.sh"
fi

# Adiciona o Flutter ao PATH garantindo que seja encontrado caso o script seja aberto com duplo clique
export PATH="$PATH:$HOME/flutter/bin"

# Resolve problema "fetch failed" no Node 18+ (IPv6) e certificados SSL no CLI da Vercel
export NODE_OPTIONS="--dns-result-order=ipv4first"
export NODE_TLS_REJECT_UNAUTHORIZED=0

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
BG_CYAN='\033[46;30m'
NC='\033[0m' # No Color


# Função para rodar app flutter perguntando qual plataforma usar
run_flutter_app() {
    local target_file=$1
    local flavor_arg=""
    if [[ "$target_file" == *"grillflow"* ]]; then flavor_arg="--flavor grillflow"; fi
    if [[ "$target_file" == *"barber"* ]]; then flavor_arg="--flavor barberflow"; fi
    if [[ "$target_file" == *"tracker"* ]]; then flavor_arg="--flavor tracker"; fi
    if [[ "$target_file" == *"admin"* ]]; then flavor_arg="--flavor admin"; fi
    if [[ "$target_file" == *"fitflow"* ]]; then flavor_arg="--flavor fitflow"; fi

    cd "${ROOT_DIR}/frontend" || return
    
    echo -e "\n${BG_CYAN}${BOLD}     Onde deseja rodar?     ${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 📱 Mobile"
    echo -e "  ${CYAN}[2]${NC} 🌐 Web"
    echo -e "  ${CYAN}[3]${NC} 💻 Desktop"
    echo -e ""
    echo -e "  ${RED}[0]${NC} ❌ Cancelar"
    echo -e ""
    read -p "👉 Opção [0-3]: " DEVICE_OPT
    
    case $DEVICE_OPT in
        1)
            echo -e "${GREEN}Iniciando no Mobile...${NC}"
            ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
            if [ -n "$ANDROID_DEV" ]; then
                RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run $flavor_arg -d \"$ANDROID_DEV\" -t \"$target_file\""
                flutter run $flavor_arg -d "$ANDROID_DEV" -t "$target_file"
            else
                echo -e "${RED}Nenhum dispositivo Android encontrado.${NC}"
                echo -e "${YELLOW}Iniciando no Chrome como fallback...${NC}"
                RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run -d chrome -t \"$target_file\""
                flutter run -d chrome -t "$target_file"
            fi
            ;;
        2)
            echo -e "${GREEN}Iniciando na Web...${NC}"
            RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run -d chrome -t \"$target_file\""
            flutter run -d chrome -t "$target_file"
            ;;
        3)
            echo -e "${GREEN}Iniciando no Desktop...${NC}"
            RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run -d linux -t \"$target_file\""
            flutter run -d linux -t "$target_file"
            ;;
        0)
            echo -e "Execução cancelada."
            RESTART_CMD=""
            ;;
        *)
            echo -e "${RED}Opção inválida.${NC}"
            RESTART_CMD=""
            ;;
    esac
    cd ..
}

# Move o APK gerado para a Área de Trabalho do Usuário com nome amigável
move_apk_to_desktop() {
    local app_name=$1
    local flavor=$2
    local dest_dir="$HOME/Desktop"
    local output_dir="frontend/build/app/outputs/flutter-apk"
    
    mkdir -p "$dest_dir"
    
    # Se um flavor foi especificado, tenta primeiro mover o arquivo com o flavor
    if [ -n "$flavor" ]; then
        if [ -f "$output_dir/app-${flavor}-release.apk" ]; then
            mv "$output_dir/app-${flavor}-release.apk" "$dest_dir/${app_name}.apk"
            echo -e "${GREEN}APK do flavor '${flavor}' renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
            return 0
        elif [ -f "$output_dir/app-${flavor}-debug.apk" ]; then
            mv "$output_dir/app-${flavor}-debug.apk" "$dest_dir/${app_name}.apk"
            echo -e "${GREEN}APK de debug do flavor '${flavor}' renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
            return 0
        fi
    fi
    
    # Se não encontrar o flavor ou se não foi especificado, tenta o padrão sem flavor
    if [ -f "$output_dir/app-release.apk" ]; then
        mv "$output_dir/app-release.apk" "$dest_dir/${app_name}.apk"
        echo -e "${GREEN}APK renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
    elif [ -f "$output_dir/app-debug.apk" ]; then
        mv "$output_dir/app-debug.apk" "$dest_dir/${app_name}.apk"
        echo -e "${GREEN}APK renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
    else
        # Se mesmo assim não achar, busca qualquer .apk na pasta, priorizando o que tem o nome do flavor se existir
        local found_apk=""
        if [ -n "$flavor" ]; then
            found_apk=$(find "$output_dir" -maxdepth 1 -name "app-${flavor}-*.apk" | head -n 1)
        fi
        if [ -z "$found_apk" ]; then
            found_apk=$(find "$output_dir" -maxdepth 1 -name "*.apk" | head -n 1)
        fi
        
        if [ -n "$found_apk" ]; then
            mv "$found_apk" "$dest_dir/${app_name}.apk"
            echo -e "${GREEN}APK renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
        else
            echo -e "${RED}Erro: Arquivo APK não encontrado na pasta de build.${NC}"
        fi
    fi
}


# Função para restaurar pasta .git em caso de erro ou interrupção
restore_git() {
    if [ -d "${ROOT_DIR}/.git_temp" ]; then
        mv "${ROOT_DIR}/.git_temp" "${ROOT_DIR}/.git" 2>/dev/null
    fi
}
trap restore_git EXIT SIGINT

# Abstração de Build Web e Deploy para Vercel
deploy_vercel() {
    local target_file=$1
    local project_name=$2
    local vercel_folder=$3

    echo -e "${GREEN}Iniciando Build Web e Deploy do ${project_name} para Vercel...${NC}"
    
    cd "${ROOT_DIR}/frontend" || return 1

    # Filtra os assets temporariamente baseado no flavor do projeto
    node scripts/filter_assets.js "${project_name}" 2>/dev/null || true

    # Define o título e ícone baseado no entrypoint
    local APP_TITLE="FlowOS"
    local APP_ICON=""
    
    if [[ "${target_file}" == *"main_grillflow"* ]]; then
        APP_TITLE="GrillFlow"
        APP_ICON="assets/logos/grillflow/grillflow.png"
    elif [[ "${target_file}" == *"main_barber"* ]]; then
        APP_TITLE="Agenda OS"
        APP_ICON="assets/logos/agendaos/logo-agendaos.png"
    elif [[ "${target_file}" == *"main_tracker"* ]]; then
        APP_TITLE="Sentinela GPS"
        APP_ICON="assets/logos/sentinelagps/icon_tracker_final.png"
    elif [[ "${target_file}" == *"main_admin"* ]]; then
        APP_TITLE="FGA OS Admin"
        APP_ICON="assets/logos/FGA OS/Logo_slogan.png"
    elif [[ "${target_file}" == *"main_fitflow"* ]]; then
        APP_TITLE="FitFlow"
        APP_ICON="assets/images/logo-atualizada.png"
    fi

    echo -e "${CYAN}Atualizando títulos e ícones temporários para a build do ${APP_TITLE}...${NC}"
    sed -i "s/<title>flow_os<\/title>/<title>${APP_TITLE}<\/title>/g" web/index.html
    sed -i "s/content=\"flow_os\"/content=\"${APP_TITLE}\"/g" web/index.html
    
    if [ -f "web/manifest.json" ]; then
        sed -i "s/\"name\": \"flow_os\"/\"name\": \"${APP_TITLE}\"/g" web/manifest.json
        sed -i "s/\"short_name\": \"flow_os\"/\"short_name\": \"${APP_TITLE}\"/g" web/manifest.json
    fi
    
    if [ -n "${APP_ICON}" ] && [ -f "${APP_ICON}" ]; then
        cp "${APP_ICON}" "web/favicon.png"
        mkdir -p web/icons
        cp "${APP_ICON}" "web/icons/Icon-192.png"
        cp "${APP_ICON}" "web/icons/Icon-512.png"
        cp "${APP_ICON}" "web/icons/Icon-maskable-192.png"
        cp "${APP_ICON}" "web/icons/Icon-maskable-512.png"
    fi

    # Roda a build
    flutter build web -t "${target_file}" --release
    local build_status=$?

    # Restaura imediatamente os arquivos web originais para não sujar o Git do desenvolvedor
    git checkout -- web/index.html web/manifest.json web/favicon.png web/icons/ 2>/dev/null
    node scripts/filter_assets.js restore 2>/dev/null || true
    
    if [ $build_status -ne 0 ]; then
        echo -e "${RED}Erro: Falha na compilação do Flutter Web. Abortando deploy.${NC}"
        return 1
    fi

    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
    
    cp vercel.json build/web/
    
    if [ -d "../${vercel_folder}" ]; then 
        echo -e "${YELLOW}Configuração existente da Vercel encontrada em: ${vercel_folder}${NC}"
        read -p "👉 Deseja resetar esta configuração para vincular a uma nova conta/projeto? (Digite 'S' para Sim, ou 'N' para Não): " RESET_VERCEL
        if [[ "$RESET_VERCEL" =~ ^[sS]$ ]]; then
            rm -rf "../${vercel_folder}"
            echo -e "${GREEN}Configuração antiga removida!${NC}"
        fi
    fi

    if [ -d "../${vercel_folder}" ]; then 
        mkdir -p build/web/.vercel
        cp -a "../${vercel_folder}/." build/web/.vercel/
    else
        echo -e "${YELLOW}>> ATENÇÃO: Configurando novo projeto na Vercel!${NC}"
        echo -e "${YELLOW}>> Siga as instruções abaixo para criar o projeto '${project_name}' (ou o nome desejado).${NC}"
        
        # Ocultar o .git para evitar link automático ao repo global
        mv "${ROOT_DIR}/.git" "${ROOT_DIR}/.git_temp" 2>/dev/null
        
        cd build/web || { restore_git; return 1; }
        # Forçar o link manual para evitar o cache global do Vercel CLI
        vercel link
        
        if [ ! -f .vercel/project.json ]; then
            echo -e "${RED}Erro: Link com a Vercel cancelado ou falhou. Abortando deploy.${NC}"
            restore_git
            cd ../..
            return 1
        fi
        cd ../..
    fi
    
    cd build/web || { restore_git; return 1; }
    vercel --prod -d
    
    restore_git
    
    cd ../..
    mkdir -p "../${vercel_folder}"
    cp -a build/web/.vercel/. "../${vercel_folder}/" 2>/dev/null
    
    cd "${ROOT_DIR}"
    echo -e "\n${GREEN}Deploy finalizado com sucesso!${NC}"
    read -p "Pressione [Enter] para voltar ao menu..."
}

# Abstração de Deploy da Página Next.js para Vercel
deploy_pagina_vercel() {
    echo -e "${GREEN}Iniciando Deploy da Página Next.js para Vercel...${NC}"
    
    cd "${ROOT_DIR}/pagina" || return 1
    
    if [ -d ".vercel" ]; then 
        echo -e "${YELLOW}Configuração existente da Vercel encontrada na pasta pagina.${NC}"
        read -p "👉 Deseja resetar esta configuração para vincular a uma nova conta/projeto? (Digite 'S' para Sim, ou 'N' para Não): " RESET_VERCEL
        if [[ "$RESET_VERCEL" =~ ^[sS]$ ]]; then
            rm -rf .vercel
            echo -e "${GREEN}Configuração antiga removida!${NC}"
        fi
    fi

    if [ ! -d ".vercel" ]; then
        echo -e "${YELLOW}>> ATENÇÃO: Configurando novo projeto na Vercel!${NC}"
        echo -e "${YELLOW}>> Siga as instruções abaixo para vincular a página ao seu projeto da Vercel.${NC}"
        vercel link
        
        if [ ! -d ".vercel" ]; then
            echo -e "${RED}Erro: Link com a Vercel cancelado ou falhou. Abortando deploy.${NC}"
            cd "${ROOT_DIR}"
            return 1
        fi
    fi
    
    echo -e "${CYAN}Enviando projeto para a Vercel...${NC}"
    vercel --prod
    
    cd "${ROOT_DIR}"
    echo -e "\n${GREEN}Deploy finalizado com sucesso!${NC}"
    read -p "Pressione [Enter] para voltar ao menu..."
}

# Abstração de Build de APK e Movimentação
build_flutter_apk() {
    local flavor=$1
    local target_file=$2
    local app_name=$3

    echo -e "${GREEN}Gerando APK do ${app_name}...${NC}"
    cd "${ROOT_DIR}/frontend" || return 1
    
    # Filtra os assets temporariamente baseado no flavor
    if [ -n "$flavor" ]; then
        node scripts/filter_assets.js "$flavor" 2>/dev/null || true
    fi
    
    # Obtém o número total de commits do Git para usar como build-number dinâmico (fallback para 3 se falhar)
    local build_number=$(git rev-list --count HEAD 2>/dev/null || echo "3")
    
    local build_status=0
    if [ -n "$flavor" ]; then
        flutter build apk --flavor "$flavor" -t "$target_file" --build-number="$build_number" || build_status=$?
    else
        flutter build apk -t "$target_file" --build-number="$build_number" || build_status=$?
    fi
    
    # Restaura o pubspec.yaml original
    node scripts/filter_assets.js restore 2>/dev/null || true
    
    if [ $build_status -ne 0 ]; then
        echo -e "${RED}Erro: Falha na compilação do APK.${NC}"
        cd "${ROOT_DIR}"
        read -p "Pressione [Enter] para voltar ao menu..."
        return 1
    fi
    
    cd "${ROOT_DIR}"
    move_apk_to_desktop "$app_name" "$flavor"
    echo -e ""
    read -p "Pressione [Enter] para voltar ao menu..."
}

# Abstração de Build de AAB e Movimentação para Área de Trabalho
build_flutter_aab() {
    local flavor=$1
    local target_file=$2
    local app_name=$3

    echo -e "${GREEN}Gerando AAB (App Bundle) do ${app_name}...${NC}"
    cd "${ROOT_DIR}/frontend" || return 1
    
    # Filtra os assets temporariamente baseado no flavor
    if [ -n "$flavor" ]; then
        node scripts/filter_assets.js "$flavor" 2>/dev/null || true
    fi
    
    # Obtém o número total de commits do Git para usar como build-number dinâmico (fallback para 3 se falhar)
    local build_number=$(git rev-list --count HEAD 2>/dev/null || echo "3")
    
    local build_status=0
    if [ -n "$flavor" ]; then
        flutter build appbundle --flavor "$flavor" -t "$target_file" --build-number="$build_number" || build_status=$?
    else
        flutter build appbundle -t "$target_file" --build-number="$build_number" || build_status=$?
    fi
    
    # Restaura o pubspec.yaml original
    node scripts/filter_assets.js restore 2>/dev/null || true
    
    if [ $build_status -ne 0 ]; then
        echo -e "${RED}Erro: Falha na compilação do AAB.${NC}"
        cd "${ROOT_DIR}"
        read -p "Pressione [Enter] para voltar ao menu..."
        return 1
    fi
    
    cd "${ROOT_DIR}"
    local output_dir="frontend/build/app/outputs/bundle/${flavor}Release"
    local dest_dir="$HOME/Desktop"
    mkdir -p "$dest_dir"
    
    if [ -f "$output_dir/app-${flavor}-release.aab" ]; then
        cp "$output_dir/app-${flavor}-release.aab" "$dest_dir/${app_name}.aab"
        echo -e "${GREEN}AAB copiado para a Área de Trabalho: ${dest_dir}/${app_name}.aab${NC}"
    else
        local found_aab=$(find "frontend/build/app/outputs/bundle" -name "*.aab" | head -n 1)
        if [ -n "$found_aab" ]; then
            cp "$found_aab" "$dest_dir/${app_name}.aab"
            echo -e "${GREEN}AAB copiado para a Área de Trabalho: ${dest_dir}/${app_name}.aab${NC}"
        else
            echo -e "${RED}Erro: Arquivo AAB não encontrado.${NC}"
        fi
    fi
    echo -e ""
    read -p "Pressione [Enter] para voltar ao menu..."
}

# Selecionar ou digitar o Slug da organização (CT) do FitFlow
select_organization() {
    local slugs=()
    local names=()
    local count=0
    
    echo -e "${CYAN}Carregando organizações do banco de dados...${NC}"
    
    # Executa o script JS e captura as linhas
    local org_list
    org_list=$(node servidor/scripts/get_orgs.js 2>/dev/null)
    local exit_status=$?
    
    if [ $exit_status -eq 0 ] && [ -n "$org_list" ]; then
        while IFS='|' read -r slug name; do
            if [ -n "$slug" ]; then
                slugs+=("$slug")
                names+=("$name")
                count=$((count+1))
            fi
        done <<< "$org_list"
    fi

    if [ $count -gt 0 ]; then
        echo -e "\n${BG_CYAN}${BOLD}     Selecione a Organização (CT) FitFlow:     ${NC}\n"
        for ((i=0; i<count; i++)); do
            echo -e "  ${CYAN}[$((i+1))]${NC} ${slugs[i]} (${names[i]})"
        done
        echo -e "  ${CYAN}[M]${NC} ⌨️  Digitar slug manualmente"
        echo -e ""
        echo -e "  ${RED}[0]${NC} ❌ Cancelar"
        echo -e ""
        
        while true; do
            read -p "👉 Opção [1-$count, M, 0]: " ORG_OPT
            if [[ "$ORG_OPT" =~ ^[0-9]+$ ]] && [ "$ORG_OPT" -ge 1 ] && [ "$ORG_OPT" -le "$count" ]; then
                local idx=$((ORG_OPT-1))
                WL_SLUG="${slugs[idx]}"
                return 0
            elif [[ "$ORG_OPT" =~ ^[mM]$ ]]; then
                echo -e ""
                read -p "👉 Digite o Slug do Cliente (ex: ctjhowntopteam): " WL_SLUG
                if [ -n "$WL_SLUG" ]; then
                    return 0
                else
                    echo -e "${RED}Slug inválido.${NC}"
                    return 1
                fi
            elif [ "$ORG_OPT" = "0" ]; then
                WL_SLUG=""
                return 1
            else
                echo -e "${RED}Opção inválida.${NC}"
            fi
        done
    else
        echo -e "${YELLOW}Aviso: Não foi possível conectar ao banco de dados ou nenhuma organização foi encontrada.${NC}"
        echo -e ""
        read -p "👉 Digite o Slug do Cliente (ex: ctjhowntopteam): " WL_SLUG
        if [ -n "$WL_SLUG" ]; then
            return 0
        else
            echo -e "${RED}Slug inválido.${NC}"
            return 1
        fi
    fi
}

while true; do
    clear
    echo -e "${CYAN}${BOLD}"
    echo '    ________               ____  _____'
    echo '   / ____/ /___ _      __ / __ \/ ___/'
    echo '  / /_  / / __ \ | /| / // / / /\__ \ '
    echo ' / __/ / / /_/ / |/ |/ // /_/ /___/ / '
    echo '/_/   /_/\____/|__/|__/ \____//____/  '
    echo -e "${NC}"
    echo -e "${BG_CYAN}${BOLD}                                          ${NC}"
    echo -e "${BG_CYAN}${BOLD}      🚀 FlowOS CLI Runner - v2.0         ${NC}"
    echo -e "${BG_CYAN}${BOLD}                                          ${NC}"
    echo -e "\n${BOLD}Selecione o módulo que deseja iniciar:${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 📅 Agenda OS"
    echo -e "  ${CYAN}[2]${NC} 🛰️  SentinelaGPS"
    echo -e "  ${CYAN}[3]${NC} 🍔 GrillFlow"
    echo -e "  ${CYAN}[4]${NC} 🏢 FGA Group"
    echo -e "  ${CYAN}[5]${NC} 🌐 Página de Apresentação (Next.js)"
    echo -e "  ${CYAN}[6]${NC} 🏋️‍♂️ FitFlow"
    echo -e ""
    echo -e "  ${RED}[0]${NC} ❌ Sair"
    echo -e ""
    read -p "👉 Opção [0-6]: " APP_OPTION

    case $APP_OPTION in
        1)
            clear
            echo -e "\n${BG_CYAN}${BOLD}           📅 Agenda OS           ${NC}\n"
            echo -e "  ${CYAN}[1]${NC} 📱 Iniciar Apenas Frontend"
            echo -e "  ${CYAN}[2]${NC} 🚀 Fazer Build Web e Enviar para Vercel"
            echo -e "  ${CYAN}[3]${NC} 📦 Gerar APK (Flutter)"
            echo -e ""
            echo -e "  ${RED}[0]${NC} 🔙 Voltar"
            echo -e ""
            read -p "👉 Opção [0-3]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Frontend (Agenda OS)...${NC}"
                    run_flutter_app "lib/main_barber.dart"
                    break
                    ;;
                2)
                    deploy_vercel "lib/main_barber.dart" "barberflow" ".vercel_barberflow"
                    ;;
                3)
                    build_flutter_apk "barberflow" "lib/main_barber.dart" "Agenda OS"
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        2)
            clear
            echo -e "\n${BG_CYAN}${BOLD}          🛰️  SentinelaGPS         ${NC}\n"
            echo -e "  ${CYAN}[1]${NC} 📱 Iniciar Apenas Frontend"
            echo -e "  ${CYAN}[2]${NC} 🏍️  Iniciar Simulador J16 (Motos)"
            echo -e "  ${CYAN}[3]${NC} 🚀 Fazer Build Web e Enviar para Vercel"
            echo -e "  ${CYAN}[4]${NC} 📦 Gerar APK (Flutter)"
            echo -e "  ${CYAN}[5]${NC} 📦 Gerar AAB (Google Play Store Bundle)"
            echo -e ""
            echo -e "  ${RED}[0]${NC} 🔙 Voltar"
            echo -e ""
            read -p "👉 Opção [0-5]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Frontend (SentinelaGPS)...${NC}"
                    run_flutter_app "lib/main_tracker.dart"
                    break
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Simulador J16 (Motos)...${NC}"
                    RESTART_CMD="cd \"$ROOT_DIR/servidor\" && node simulador_j16.js"
                    cd servidor && node simulador_j16.js
                    break
                    ;;
                3)
                    deploy_vercel "lib/main_tracker.dart" "sentinelagps" ".vercel_tracker"
                    ;;
                4)
                    build_flutter_apk "tracker" "lib/main_tracker.dart" "SentinelaGPS"
                    ;;
                5)
                    build_flutter_aab "tracker" "lib/main_tracker.dart" "SentinelaGPS"
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        3)
            clear
            echo -e "\n${BG_CYAN}${BOLD}           🍔 GrillFlow            ${NC}\n"
            echo -e "  ${CYAN}[1]${NC} 📱 Iniciar Apenas Frontend"
            echo -e "  ${CYAN}[2]${NC} 🚀 Fazer Build Web e Enviar para Vercel"
            echo -e "  ${CYAN}[3]${NC} 📦 Gerar APK (Flutter)"
            echo -e ""
            echo -e "  ${RED}[0]${NC} 🔙 Voltar"
            echo -e ""
            read -p "👉 Opção [0-3]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Frontend (GrillFlow)...${NC}"
                    run_flutter_app "lib/main_grillflow.dart"
                    break
                    ;;
                2)
                    deploy_vercel "lib/main_grillflow.dart" "grillflow" ".vercel_grillflow"
                    ;;
                3)
                    build_flutter_apk "grillflow" "lib/main_grillflow.dart" "GrillFlow"
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        4)
            clear
            echo -e "\n${BG_CYAN}${BOLD}           🏢 FGA Group            ${NC}\n"
            echo -e "  ${CYAN}[1]${NC} 📱 Iniciar Apenas Frontend"
            echo -e "  ${CYAN}[2]${NC} 🚀 Fazer Build Web e Enviar para Vercel"
            echo -e "  ${CYAN}[3]${NC} 📦 Gerar APK (Flutter)"
            echo -e ""
            echo -e "  ${RED}[0]${NC} 🔙 Voltar"
            echo -e ""
            read -p "👉 Opção [0-3]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Frontend (FlowOS Admin)...${NC}"
                    run_flutter_app "lib/main_admin.dart"
                    break
                    ;;
                2)
                    deploy_vercel "lib/main_admin.dart" "flowos-admin" ".vercel_admin"
                    ;;
                3)
                    build_flutter_apk "admin" "lib/main_admin.dart" "FGA_Group"
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        5)
            clear
            echo -e "\n${BG_CYAN}${BOLD}     🌐 Página de Apresentação (Next.js)     ${NC}\n"
            echo -e "  ${CYAN}[1]${NC} 💻 Iniciar Servidor de Desenvolvimento (dev)"
            echo -e "  ${CYAN}[2]${NC} 🚀 Fazer Deploy na Vercel"
            echo -e ""
            echo -e "  ${RED}[0]${NC} 🔙 Voltar"
            echo -e ""
            read -p "👉 Opção [0-2]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Página Next.js...${NC}"
                    RESTART_CMD="cd \"$ROOT_DIR/pagina\" && npm run dev"
                    cd "${ROOT_DIR}/pagina" && npm run dev
                    break
                    ;;
                2)
                    deploy_pagina_vercel
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        6)
            clear
            echo -e "\n${BG_CYAN}${BOLD}           🏋️‍♂️ FitFlow           ${NC}\n"
            echo -e "  ${CYAN}[1]${NC} 📱 Iniciar Apenas Frontend (Padrão)"
            echo -e "  ${CYAN}[2]${NC} 🚀 Fazer Build Web e Enviar para Vercel"
            echo -e "  ${CYAN}[3]${NC} 📦 Gerar APK Padrão (FitFlow)"
            echo -e "  ${CYAN}[4]${NC} 🏷️  Gerar APK White Label (Cliente Específico)"
            echo -e "  ${CYAN}[5]${NC} ⚡ Emular White Label via USB (Cliente Específico)"
            echo -e ""
            echo -e "  ${RED}[0]${NC} 🔙 Voltar"
            echo -e ""
            read -p "👉 Opção [0-5]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Frontend (FitFlow)...${NC}"
                    run_flutter_app "lib/main_fitflow.dart"
                    break
                    ;;
                2)
                    deploy_vercel "lib/main_fitflow.dart" "fitflow" ".vercel_fitflow"
                    ;;
                3)
                    build_flutter_apk "fitflow" "lib/main_fitflow.dart" "FitFlow"
                    ;;
                4)
                    select_organization
                    if [ -n "$WL_SLUG" ]; then
                        echo -e "${GREEN}Gerando APK White Label para o cliente '$WL_SLUG'...${NC}"
                        cd "${ROOT_DIR}/frontend" || return 1
                        export FLOWOS_API_URL="http://167.172.136.42:4000"
                        ./build_client.sh "$WL_SLUG" apk
                        local build_status=$?
                        cd "${ROOT_DIR}"
                        if [ $build_status -eq 0 ]; then
                            mkdir -p "$HOME/Desktop"
                            cp "${ROOT_DIR}/frontend/build/app/outputs/flutter-apk/app-fitflow-release.apk" "$HOME/Desktop/${WL_SLUG}.apk" 2>/dev/null
                            echo -e "${GREEN}Sucesso! APK White Label copiado para: $HOME/Desktop/${WL_SLUG}.apk${NC}"
                        fi
                    fi
                    read -p "Pressione [Enter] para continuar..."
                    ;;
                5)
                    select_organization
                    if [ -n "$WL_SLUG" ]; then
                        echo -e "\n${BG_CYAN}${BOLD}   Qual backend deseja utilizar para emular?   ${NC}\n"
                        echo -e "  ${CYAN}[1]${NC} 💻 Localhost (Servidor Local — recomendado para rede corporativa/testes)"
                        echo -e "  ${CYAN}[2]${NC} 🌐 VPS Remota (Produção/Homologação — 167.172.136.42)"
                        echo -e ""
                        read -p "👉 Escolha [1-2]: " SERVER_OPT
                        
                        cd "${ROOT_DIR}/frontend" || return 1
                        
                        if [ "$SERVER_OPT" = "1" ]; then
                            echo -e "${YELLOW}Configurando redirecionamento ADB para a porta 4000...${NC}"
                            adb reverse tcp:4000 tcp:4000 2>/dev/null || echo -e "${RED}Aviso: adb reverse falhou. Garanta que o dispositivo Android esteja conectado via USB e com Depuração USB ativada.${NC}"
                            
                            export FLOWOS_API_URL="http://localhost:4000"
                            export FLOWOS_SERVER_URL="http://localhost:4000"
                        else
                            export FLOWOS_API_URL="http://167.172.136.42:4000"
                            unset FLOWOS_SERVER_URL
                        fi
                        
                        echo -e "${GREEN}Iniciando emulação White Label para o cliente '$WL_SLUG'...${NC}"
                        ./build_client.sh "$WL_SLUG" run
                        cd "${ROOT_DIR}"
                    fi
                    read -p "Pressione [Enter] para continuar..."
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;

            
        0)
            echo -e "Saindo..."
            exit 0
            ;;
            
        *)
            echo -e "${RED}Opção inválida.${NC}"
            sleep 1
            ;;
    esac
done

# Pausa para que o terminal não feche imediatamente em caso de erro
while true; do
    echo -e "\n${RED}${BOLD}⚠️  O aplicativo foi encerrado ou encontrou um erro.${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 🔄 Reiniciar Aplicativo"
    echo -e "  ${CYAN}[2]${NC} 🔙 Voltar ao Menu Principal"
    echo -e ""
    echo -e "  ${RED}[0]${NC} ❌ Sair do Script"
    echo -e ""
    read -p "👉 Opção [0-2]: " END_OPT

    case "$END_OPT" in
        1)
            if [ -n "$RESTART_CMD" ]; then
                echo -e "${GREEN}Reiniciando aplicativo...${NC}"
                eval "$RESTART_CMD"
            else
                echo -e "${RED}Nenhum aplicativo configurado para reiniciar.${NC}"
            fi
            ;;
        2)
            echo -e "Voltando ao menu..."
            cd "${ROOT_DIR}"
            exec "$0"
            ;;
        0|*)
            echo -e "Fechando o terminal..."
            exit 0
            ;;
    esac
done
